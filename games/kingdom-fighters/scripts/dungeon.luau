-- world: none
-- The six dungeons and the Deep: a floor for a party, its rooms, traps, gate and what it pays (dungeon_runner.gd, dungeon_run.gd, deep_rules.gd).
--
-- Dungeon.go(p, opts): the leader takes the party down. opts: theme = "crypt", floor = 1..3 (or level = the original's 1..4), monster_level (the party's average when nil), seed,
--     daily = true (today's seed), deep = depth 1..20 (the theme comes from the seed), weekly = true (this week's Depth). -> true, or false and why not.
-- Dungeon.page(p): what the Gatekeeper shows: {monster_level, dungeons = {{id, name, race, recommended = {from, to}, open, cleared, pick, floors = {{number, level, name, line, open, cleared}}}},
--     deep = {open, depth (highest open to the party), best, last, weekly = {depth, open, ticks}, text}}
-- Dungeon.map(p): {w, h, floor (1 = floor, row by row), seen ([y * w + x + 1] = true), rooms, tile_m, corner, players = {{x, z, tx, ty, color, dead, me}}, gate = {tx, ty} or nil, all, title, sub} or nil
-- Dungeon.run(p): the run a player is in: {theme, floor, level, depth, monster_level, seed, state = "build" | "play" | "won" | "lost", curses, clock, ...}
-- Dungeon.use(p): the Interact key; Dungeon.give_up(p): back to the courtyard (a won floor still pays). Dungeon.clock_text(ticks60) -> "12:00".
local U = require("units")
local DB = require("db")
local F = require("fight")
local Go = require("go")
local Party = require("party")
local Gen = require("dgen")
local Build = require("dtheme_build")
local Deep = Gen.Deep
local Dungeon = {}
local W, T = Gen.W, 1.6
local floor, min, max = math.floor, math.min, math.max
local found = {}
local function opt(name)
    if found[name] == nil then
        local ok, m = pcall(require, name)
        found[name] = ok and type(m) == "table" and m or false
    end
    return found[name] or nil
end
-- Another part's function, when that part is there.
local function call(name, fn, ...)
    local m = opt(name)
    if m and m[fn] then
        local ok, a, b = pcall(m[fn], ...)
        if ok then return a, b end
        game.log("dungeon: " .. name .. "." .. fn .. ": " .. tostring(a))
    end
    return nil
end
local SLOTS, EDITS, NEAR, SEE, REACH = 8, 56, 12, 6, 3.6    -- edits a tick; tiles round a room at which its monsters appear; tiles seen; metres from the gate
local USUAL_FAR, BOSS_FAR = 13, 15.5    -- the camera's metres: a boss is up to four metres tall
local HOME_HOUR = 15.5    -- the world's own (lighting.toml)
local COLORS = {"#5A9BE8", "#6FBF5A", "#A66CFF", "#4FD0D0"}
local runs, of = {}, {}

-- ---- who may go where ------------------------------------------------------------------------------------------------------------
local function char_of(p) return call("sheet", "char", p) end
local function level_of(p) local c = char_of(p) return c and c.level or 1 end
local function cleared(p, theme) local c = char_of(p) return c and c.floors and c.floors[theme] or 0 end
local function dungeon_open(p, i) return i <= 1 or cleared(p, Gen.THEMES[i - 1]) >= #Gen.theme(Gen.THEMES[i - 1]).floor_levels end
local function floor_open(p, i, n) return dungeon_open(p, i) and n <= cleared(p, Gen.THEMES[i]) + 1 end
local function deep_open(p)
    local D, c = Deep.cfg(), char_of(p)
    if not c or c.level < D.open_level or cleared(p, D.open_theme) < D.open_floor then return 0 end
    return U.clamp(c.deep_open or 1, 1, D.last_depth)
end
local function party_depth(p)
    local low = Deep.cfg().last_depth
    for _, m in Party.of(p).members do low = min(low, deep_open(m)) end
    return low
end
local function average(p)
    local sum, list = 0, Party.of(p).members
    for _, m in list do sum += level_of(m) end
    return U.clamp(floor((sum * 2 + #list) / (#list * 2)), 1, 30)
end
-- The Kingdom's own clock stands in for the calendar.
local function now() return call("realm", "now") or game.time() end
local function this_week() return Deep.week(now()) end
function Dungeon.clock_text(ticks)
    local s = math.ceil(max(ticks, 0) / 60)
    return string.format("%d:%02d", s // 60, s % 60)
end
function Dungeon.page(p)
    local out = {monster_level = average(p), dungeons = {}}
    for i, id in Gen.THEMES do
        local t = Gen.theme(id)
        local done = cleared(p, id)
        local d = {id = id, name = t.name, race = t.race, recommended = {t.recommended_levels.x, t.recommended_levels.y}, open = dungeon_open(p, i), cleared = done, pick = U.clamp(done + 1, 1, #t.floor_levels), floors = {}}
        for n, level in t.floor_levels do
            table.insert(d.floors, {number = n, level = level, name = Gen.level(t, level).name, line = (t.gatekeeper_lines or {})[level] or "", open = floor_open(p, i, n), cleared = n <= done})
        end
        table.insert(out.dungeons, d)
    end
    local D, c = Deep.cfg(), char_of(p)
    local depth = party_depth(p)
    out.deep = {open = depth > 0, depth = depth, best = c and c.deep_best or 0, last = D.last_depth, clock = Dungeon.clock_text(D.clock_ticks), monster_level = D.base_level + depth, curses = Deep.curse_count(depth),
        weekly = {depth = D.weekly_depth, open = depth >= D.weekly_depth, ticks = c and c.week == this_week() and c.week_ticks or 0},
        text = depth > 0 and "Depth " .. depth .. ": monsters at level " .. D.base_level + depth .. ", " .. Dungeon.clock_text(D.clock_ticks) .. " on the sand."
            or "Opens at level " .. D.open_level .. ", once the last floor of the Dragon's Roost is beaten."}
    return out
end
-- The Gatekeeper's {deep = true, depth = n} is the same as {deep = n}.
local function plain(o)
    o = table.clone(o or {})
    if o.deep == true then o.deep = o.depth or 1 end
    if o.weekly then o.deep, o.seed = Deep.cfg().weekly_depth, Deep.weekly_seed(this_week()) end
    return o
end
function Dungeon.go(p, o)
    o = plain(o)
    if Party.of(p).leader ~= p then return false, "Your party's leader decides." end
    if o.deep then
        if o.deep < 1 or o.deep > party_depth(p) then return false, "That Depth is not open to all of you." end
    else
        local i = table.find(Gen.THEMES, o.theme or "crypt")
        local n = o.floor or o.level and max(Gen.floor_of(Gen.theme(Gen.THEMES[i or 1]), o.level), 1) or 1
        if not i or not floor_open(p, i, n) then return false, "That floor is still shut." end
        o.theme, o.floor, o.level = Gen.THEMES[i], n, nil
    end
    return Go.to(p, "dungeon", o)
end

-- ---- where things are ------------------------------------------------------------------------------------------------------------
local function spot(run, t) return {x = run.corner.x + (t.x + 0.5) * T, y = 0, z = run.corner.z + (t.y + 0.5) * T} end
local function tile_of(run, pos) return floor((pos.x - run.corner.x) / T), floor((pos.z - run.corner.z) / T) end
local function fighter(p) return call("player", "fighter", p) end
local function each(run, fn) for _, p in run.members do if of[p] == run then fn(p) end end end
local function say(run, text, kind) each(run, function(p) call("ui", "toast", p, text, kind) end) end
local function note(run, title, sub, color, seconds) each(run, function(p) call("hud", "note", p, title, sub, color, seconds) end) end
-- At a place it is heard by all who stand near; without one by every member.
local function cue(run, name, pos, volume)
    if pos then call("sound", "cue", name, pos, volume) else each(run, function(p) call("sound", "cue", name, p, volume) end) end
end
-- Fighters stay on the floor and out of what stands on it.
local function blocked_by(run)
    local map, cx, cz = run.map, run.corner.x, run.corner.z
    local solid = run.plan.solid
    return function(x, z, r)
        local lx, lz = (x - cx) / T, (z - cz) / T
        r = (r or 0) / T
        for ty = floor(lz - r), floor(lz + r) do
            for tx = floor(lx - r), floor(lx + r) do
                local k = ty * W + tx + 1
                if tx < 0 or ty < 0 or tx >= W or map.floor[k] ~= 1 or solid[k] then
                    local dx, dz = max(tx - lx, 0, lx - tx - 1), max(ty - lz, 0, lz - ty - 1)
                    if dx * dx + dz * dz < r * r or dx + dz == 0 then return true end
                end
            end
        end
        return false
    end
end

-- ---- making a floor ----------------------------------------------------------------------------------------------------------------
local function clear_things(run)
    for _, id in run.things or {} do if game.entity(id) then game.remove(id) end end
    for _, id in run.lit or {} do game.unmark(id) end
    run.things, run.spikes, run.crates, run.bars, run.lit, run.stood = {}, {}, {}, nil, {}, {}
    call("foes", "clear", run.place)
    call("loot", "clear", run.place)
    if F.clear then F.clear(run.place) end
end
local function thing(run, spec)
    local id = game.spawn(spec)
    table.insert(run.things, id)
    return id
end
local function light(run, p)
    local th = run.look
    local l = table.clone(th.light)
    l.time = nil
    game.set_time_of_day(th.light.time, nil, p)
    game.set_lighting(l, p)
    call("camera", "far", p, USUAL_FAR)
    game.set_movement({walk = 5.2, run = 5.2, jump = 0, step = 0.65}, p)    -- over bones and candles
    if run.lamps[p] then game.unmark(run.lamps[p]) end
    run.lamps[p] = game.light(p, 9, {color = th.lamp, strength = 1.2, height = 2.6})
end
local function unlight(run, p)
    if run.lamps[p] then game.unmark(run.lamps[p]) run.lamps[p] = nil end
    if game.entity(p) then
        call("camera", "far", p, USUAL_FAR)
        game.set_movement(nil, p)
        game.set_lighting(nil, p)
        game.set_time_of_day(HOME_HOUR, nil, p)
    end
end
local function titles(run)
    if run.depth > 0 then return "The Deep, Depth " .. run.depth, run.data.name end
    -- "Crypt II: the Champions' Hall" is the original's own count, which starts below ours: only the hall's name
    local hall = string.match(run.map.name, ":%s*(.+)$") or run.map.name
    return run.data.name .. ", floor " .. run.floor, (string.gsub(hall, "^%l", string.upper))
end
-- The figures of a floor and of what its boss calls are read while the way is dark.
local RIGS = require("look_rigs")
local HIDES = {troll = {"bog", "frost", "mountain"}, dragonkin = {"ember", "frost"}}
local function figures(run)
    local Look = opt("look")
    if not Look or not Look.want then return end
    local race, asked = run.data.race, {}
    local function want(name)
        if name and not asked[name] then
            asked[name] = true
            if RIGS[name] then Look.want(name) end
        end
    end
    local function scan(v, deep)
        if type(v) == "string" then
            want(string.match(v, "([%w_]+)$"))
            if string.sub(v, 1, 1) == "@" and deep > 0 then scan(DB.ref(v), deep - 1) end
        elseif type(v) == "table" and deep > 0 then for _, x in v do scan(x, deep - 1) end end
    end
    for _, s in run.map.spawns do
        want(s.fighter)
        want(s.unit)
        if s.archer or s.rank == "grunt" then want(s.unit .. "_bow") end
        if s.rank == "boss" then scan(DB.by_id("units", s.unit), 3) end
    end
    local names = {}
    for name in asked do if RIGS[name] then table.insert(names, name) end end
    for _, name in names do for _, hide in HIDES[race] or {} do want(name .. "_" .. hide) end end
end
-- Opts of one floor -> the run's fields; the map is made at once, its stones over the next ticks.
local function begin(run, o)
    local D = Deep.cfg()
    clear_things(run)
    run.depth = o.deep or 0
    run.seed = o.seed or (o.daily and Gen.daily_seed(floor(now() / 86400))) or game.random(1, 999999)
    run.theme = run.depth > 0 and Deep.theme(run.seed) or o.theme or "crypt"
    run.data, run.look = Gen.theme(run.theme), require("dtheme_" .. run.theme)
    local levels = run.data.floor_levels
    run.floor = run.depth > 0 and (D.floor_number > 0 and D.floor_number or #levels) or o.floor or max(Gen.floor_of(run.data, o.level or 0), 1)
    run.level = levels[run.floor]
    run.monster_level = run.depth > 0 and D.base_level + run.depth or U.clamp(o.monster_level or average(run.members[1]), 1, 30)
    run.weekly = run.depth == D.weekly_depth and run.seed == Deep.weekly_seed(this_week())
    run.curses = run.depth > 0 and Deep.curses(run.depth, run.seed) or {}
    run.clock, run.ticks, run.clear_ticks = run.depth > 0 and Deep.clock(run.depth, run.seed) or 0, 0, 0
    run.party = #run.members
    run.map = Gen.make{theme = run.theme, level = run.level, seed = run.seed, party = run.party, monster_level = run.monster_level, depth = run.depth}
    run.state, run.started, run.at, run.plan, run.kills, run.sand_said, run.fell = "build", game.tick(), nil, nil, 0, false, false
    run.paid, run.seen, run.rooms, run.roamer, run.boss, run.gate_open = {}, {}, {}, nil, nil, nil
    run.asked = {}
    for i, r in run.map.rooms do run.rooms[i] = {data = r, monsters = {}, inner = Gen.grow(r.rect, -1), near = Gen.grow(r.rect, NEAR)} end
    run.maker = coroutine.create(Build.plan)
    figures(run)
    -- Nobody sees the place before it stands; they wait where it will be.
    each(run, function(p)
        game.after(0, function() if of[p] == run and run.state == "build" then game.ui_set(p, "fade", 1) end end)
        call("ui", "close", p)    -- a friend may still be reading how the last floor ended
        call("player", "lock", p, true)
    end)
end
local function gate_place(run)
    local g = run.plan.gate
    return {x = run.corner.x + g.x / 16, y = 0, z = run.corner.z + g.z / 16}
end
-- A player's fighter onto the floor of a run.
local function seat(run, p, at)
    local f = fighter(p)
    if f then
        if f.dead then call("player", "rise", p, nil, nil) end
        F.enter(f, run.place, at)
        F.renew(f)
        f.tombstone = true
    else game.move(p, at) end
    light(run, p)
    call("player", "lock", p, false)
    call("sound", "place", p, run.theme)
    local title, sub = titles(run)
    call("hud", "set", p, "place", run.depth > 0 and title or title .. ": " .. sub)
    call("hud", "set", p, "goal", "Reach the exit gate.")
end
local function open_floor(run)
    local map, plan = run.map, run.plan
    run.state = "play"
    run.blocked = blocked_by(run)
    F.arena(run.place, {blocked = run.blocked, ground = function() return 0 end})
    -- spikes: one entity a tile, below the floor until they rise
    for _, f in map.features do
        if f.kind == "spikes" then
            local at = spot(run, f.tile)
            at.y = -1.2
            table.insert(run.spikes, {id = thing(run, {kind = "spikes", pos = at, model = "dg_" .. run.look.prefix .. "spikes"}), f = f, pos = at, y = -1.2, room = f.room})
        elseif f.kind == "chest" then run.gate_tile = run.gate_tile or f.tile end
    end
    for _, b in plan.breakables do
        local at = {x = run.corner.x + b.x, y = 0, z = run.corner.z + b.z}
        table.insert(run.crates, {id = thing(run, {kind = "breakable", pos = at, yaw = game.random(0, 3) * 90, model = "dg_" .. b.model}), pos = at, model = b.model})
    end
    local g = gate_place(run)
    local out = plan.gate.out
    -- the bars stand at the gate's mouth; a model's own way is the stamp's turned round
    run.bars = {id = thing(run, {kind = "gate", pos = {x = g.x - out.x * 0.5, y = 0, z = g.z - out.y * 0.5}, yaw = out.x ~= 0 and 90 or 0, model = plan.gate.low and "dg_gate_bars_low" or "dg_gate_bars"}), y = 0}
    run.gate_at = {x = g.x - out.x * 1.6, y = 0, z = g.z - out.y * 1.6}
    local title, sub = titles(run)
    local i = 0
    each(run, function(p)
        i += 1
        seat(run, p, spot(run, map.start_tiles[(i - 1) % 4 + 1]))
        game.after(0.25, function() if of[p] == run then game.ui_set(p, "fade", nil) end end)
    end)
    note(run, title, sub, nil, 3.5)
    if run.depth > 0 then
        say(run, "The Deep, Depth " .. run.depth .. ": " .. run.data.name .. ". " .. Dungeon.clock_text(run.clock) .. " on the sand.")
        for _, c in run.curses do say(run, "Cursed: " .. c.name .. ", " .. string.lower(c.line) .. ".", "bad") end
    end
    run.built = {ticks = game.tick() - run.started, ops = #plan.ops}
end
local function work(run)
    if run.maker then
        local ok, plan = coroutine.resume(run.maker, run.map, run.look)
        if not ok then
            game.log("dungeon " .. run.theme .. " " .. run.seed .. ": " .. tostring(plan))
            run.maker = nil
            each(run, function(p) call("player", "lock", p, false) Go.home(p, "broken") end)
        elseif coroutine.status(run.maker) == "dead" then
            run.maker, run.plan, run.at = nil, plan, 1
            Build.empty(run.corner, run.look.base)
        end
        return true
    elseif run.at then
        run.at = Build.place(run.plan.ops, run.at, EDITS, run.corner)
        if not run.at then run.wait = 0 end    -- a moment for the players' machines to draw it, and for the figures
        return true
    elseif run.wait then
        run.wait += 1
        if run.wait >= 6 and not call("look", "wanted") or run.wait >= 75 then run.wait = nil open_floor(run) end
    end
    return false
end

-- ---- monsters ------------------------------------------------------------------------------------------------------------------------
local function spawn(run, s, asleep)
    local curse = run.curses
    local room = run.map.rooms[s.room + 1]
    local mid = spot(run, Gen.center(room.rect))
    local at = spot(run, s.tile)
    local o = {race = run.data.race, unit = s.rank == "boss" and s.unit or s.rank, level = s.level, pos = at, yaw = math.atan2(mid.z - at.z, mid.x - at.x), place = run.place, party = run.party,
        variant = s.tile.x + s.tile.y, dungeon = true, archer = s.archer, dormant = asleep or nil, drop = s.drop, mini_boss = s.mini, home = at,
        damage_percent = curse.fury and curse.fury.percent or nil, health_percent = curse.thick_hide and curse.thick_hide.percent or nil, no_potions = curse.dry and true or nil}
    if s.fighter then o.fighter = "race_fighters/" .. run.data.race .. "/" .. s.fighter end
    local state = run.rooms[s.room + 1]
    if s.trigger ~= "roam" then o.pack = state.monsters end
    local f
    if s.rank == "boss" then
        o.arena = {pos = mid, radius = min(room.rect.w, room.rect.h) * T / 2 - 0.4}
        f = call("foes", "boss", o)
        run.boss = f
    else f = call("foes", "spawn", o) end
    if f then
        f.dungeon = {rank = s.rank, room = s.room, level = s.level, fighter = s.fighter}
        if s.trigger ~= "roam" then table.insert(state.monsters, f) end
    end
    return f
end
-- The sleeping ones stand in a room before anybody can see into it.
local function fill(run, state)
    state.filled = true
    for _, s in run.map.spawns do if s.room == state.data.id and s.trigger == "idle" then spawn(run, s, true) end end
end
local function name_card(id, race)
    local f = DB.get("race_fighters/" .. race .. "/" .. id)
    return f and f.display_name, f and f.epithet, f and f.intro
end
local function wake(run, state)
    state.entered = true
    if not state.filled then fill(run, state) end
    local id, ambush = state.data.id, false
    for _, s in run.map.spawns do
        if s.room == id and (s.trigger == "ambush" or s.trigger == "enter") then
            local f = spawn(run, s, false)
            if s.trigger == "ambush" then
                ambush = true
                call("fx", "at", "spawn", spot(run, s.tile))
            end
            if s.fighter then
                local name, epithet, intro = name_card(s.fighter, run.data.race)
                if name then note(run, name, epithet .. (intro ~= "" and ": \"" .. intro .. "\"" or ""), "#FF9A6A", 4) end
            elseif s.rank == "boss" and f then
                note(run, f.name, select(2, titles(run)), "#FF6A5A", 3.5)
                cue(run, "boss_warn")
                each(run, function(p)
                    call("camera", "far", p, BOSS_FAR)
                    call("hud", "boss", p, f)
                    call("sound", "music", p, call("sound", "boss_track", s.unit) or "boss")
                end)
            end
        elseif s.room == id and s.fighter and s.trigger == "idle" then
            local name, epithet, intro = name_card(s.fighter, run.data.race)
            if name then note(run, name, epithet .. (intro ~= "" and ": \"" .. intro .. "\"" or ""), "#FF9A6A", 4) end
        end
    end
    if ambush then
        note(run, "An ambush!", nil, "#FF8A6A", 2)
        cue(run, "ambush", spot(run, Gen.center(state.data.rect)))
    end
    for _, f in state.monsters do if f.dormant == true then f.dormant = false end end
end
local function living(f) return not f.gone and (not f.dead or f.foes and f.foes.bones) end
local function room_done(run, state)
    for _, f in state.monsters do if living(f) then return false end end
    if state.data.id == run.map.chest_room then
        -- soldiers a boss called count as well, as long as they stand in its room
        for _, f in F.list(run.place) do
            if f.team ~= "kingdom" and living(f) and f ~= run.roamer then
                local x, y = tile_of(run, f.pos)
                if Gen.has(state.data.rect, x, y) then return false end
            end
        end
    end
    return true
end

-- The roaming Fighter of the deep Depths: over the main path's rooms, there and back, until it sees somebody.
local function route(run, from)
    local map, solid = run.map, run.plan.solid
    local function walk(a, b)
        local came, list, h = {[a.y * W + a.x] = a}, {a}, 1
        while list[h] and not came[b.y * W + b.x] do
            local t = list[h]
            h += 1
            for _, d in {{1, 0}, {0, 1}, {-1, 0}, {0, -1}} do
                local x, y = t.x + d[1], t.y + d[2]
                local k = y * W + x
                if not came[k] and Gen.is_floor(map, x, y) and (not solid[k + 1] or x == b.x and y == b.y) then
                    came[k] = t
                    table.insert(list, {x = x, y = y})
                end
            end
        end
        local out, t = {}, b
        if not came[b.y * W + b.x] then return out end
        while t.x ~= a.x or t.y ~= a.y do
            table.insert(out, 1, t)
            t = came[t.y * W + t.x]
        end
        return out
    end
    local there, at = {from}, from
    for k = 2, #map.main_path - 1 do
        local r = map.rooms[map.main_path[k] + 1]
        local c = Gen.center(r.rect)
        if r.kind == "rest" then c = {x = c.x, y = c.y + 2} end    -- beside the well, not in it
        for _, t in walk(at, c) do table.insert(there, t) end
        at = c
    end
    for k = #there - 1, 2, -1 do table.insert(there, there[k]) end
    return there
end
local function roam(run)
    local f = run.roamer
    if not f then
        for _, s in run.map.spawns do
            if s.trigger == "roam" and not run.roamed then
                run.roamed = true
                f = spawn(run, s, true)
                run.roamer, run.route, run.leg = f, f and route(run, s.tile) or nil, 2
            end
        end
        if not f then run.roamed = true return end
    end
    if f.gone or f.dead or run.hunting then return end
    local sight = U.m(Deep.cfg().roam_sight_px)
    local seen = f.dormant ~= true
    each(run, function(p)
        local t = fighter(p)
        if t and not t.dead and U.dist(t.pos, f.pos) <= sight then seen = true end
    end)
    if seen then
        run.hunting = true
        f.dormant = false
        note(run, "The roaming Race Fighter has seen you!", f.name, "#FF8A6A", 3)
        cue(run, "hunted")
        return
    end
    if #run.route < 2 then return end
    local to = spot(run, run.route[run.leg])
    local dx, dz = to.x - f.pos.x, to.z - f.pos.z
    local d, step = math.sqrt(dx * dx + dz * dz), U.m(Deep.cfg().roam_speed_px * 2)
    if d <= step then run.leg = run.leg % #run.route + 1 return end
    f.yaw = math.atan2(dz, dx)
    f.shown_yaw = f.yaw
    F.warp(f, {x = f.pos.x + dx / d * step, y = 0, z = f.pos.z + dz / d * step})
end

-- ---- traps -----------------------------------------------------------------------------------------------------------------------------
local function traps(run)
    local tick = game.tick() * 2
    local t, risen = run.data, nil
    for _, s in run.spikes do
        if run.rooms[s.room + 1].filled then
            local at = (tick + s.f.phase) % s.f.period
            local up = at < s.f.up
            -- the tips show a moment before they rise
            local y = up and 0 or at > s.f.period - 24 and -0.72 or -1.2
            if y ~= s.y then
                if up and s.y < 0 then risen = s.pos end
                s.y = y
                game.move(s.id, {x = s.pos.x, y = y, z = s.pos.z})
            end
            s.up = up
        end
    end
    if #run.spikes == 0 then return end
    if risen then cue(run, "armor_clang", risen, 0.3) end
    each(run, function(p)
        local f = fighter(p)
        if not f or f.dead or (f.spiked or -1000) + t.trap_hit_gap_ticks > tick then return end
        local x, y = tile_of(run, f.pos)
        for _, s in run.spikes do
            if s.up and s.f.tile.x == x and s.f.tile.y == y then
                f.spiked = tick
                run.hurt_by_trap = true
                F.hurt(f, t.trap_damage_percent, nil, {kind = "hazard", percent = true, true_damage = true})
                call("fx", "at", "trap", f.pos)
                break
            end
        end
    end)
end

-- ---- things that break -------------------------------------------------------------------------------------------------------------------
local STUFF = {urn = "dg_clay", barrel = "dg_wood", crate = "dg_wood_pale"}
local function smash(run, pos, reach, dir)
    for i = #run.crates, 1, -1 do
        local c = run.crates[i]
        local dx, dz = c.pos.x - pos.x, c.pos.z - pos.z
        local d = math.sqrt(dx * dx + dz * dz)
        if d <= reach + 0.45 and (not dir or d < 0.8 or (dx * dir.x + dz * dir.z) / d > 0.3) then
            table.remove(run.crates, i)
            for k = 1, 3 do game.effect("debris", {x = c.pos.x, y = 0.25 * k, z = c.pos.z}, {x = 0, y = 1, z = 0}, STUFF[c.model]) end
            game.sound("break", c.pos, 0.7, c.model == "urn" and "glass" or "wood")
            game.remove(c.id)
        end
    end
end
F.on("active", function(f, act)
    local run = f.player and of[f.player]
    if not run or run.state == "build" or #run.crates == 0 then return end
    local a = act.a
    if act.slot ~= "dodge" and a.kind ~= 1 and (a.heal or 0) <= 0 then
        local wide = (a.area_radius or 0) > 0
        -- a shot breaks what stands right before the archer, and where it ends
        smash(run, f.pos, max(U.m(wide and a.area_radius or a.reach or 0), a.projectile and 0.6 or 0) + f.r, not wide and U.dir(f.yaw) or nil)
    end
end)
F.on("shot_end", function(s)
    local o = s.src or s.owner
    local run = o and type(o) == "table" and o.player and of[o.player]
    if run and run.state ~= "build" and s.pos and #run.crates > 0 then smash(run, s.pos, 0.5) end
end)

-- ---- falling and rising --------------------------------------------------------------------------------------------------------------------
local function result(run, p, r)
    if opt("ui") then call("ui", "open", p, "result", r) else game.tell(p, r.title) end
end
local function lose(run)
    run.state = "lost"
    run.again = {theme = run.theme, floor = run.floor, monster_level = run.monster_level, deep = run.depth > 0 and run.depth or nil}
    cue(run, "defeat")
    note(run, "You fell", nil, "#FF6A5A", 3)
    run.show = game.tick() + 50
end
local function fallen(run)
    each(run, function(p)
        if call("ui", "is_open", p) then return end
        result(run, p, {title = "Loot from your run", won = false, loot = {}, numbers = {{"Monsters", run.kills}},
                lines = {run.depth > 0 and "You fell in the Deep, Depth " .. run.depth .. "." or "You fell in the " .. run.data.name .. ", floor " .. run.floor .. ".", "The run's loot is lost. The experience of your kills is kept."},
                buttons = {{id = "leave", text = "Back to the castle"}, run.members[1] == p and {id = "again", text = "Try again"} or nil},
                done = function(id) if id == "again" and of[p] == run and run.state == "lost" then begin(run, run.again) else Go.home(p, "fell") end end})
    end)
end
local function on_fall(p, f)
    local run = of[p]
    if not run or run.state == "build" then return false end
    run.fell = true
    local up = false
    each(run, function(m) local t = fighter(m) if t and not t.dead then up = true end end)
    if up then
        cue(run, "tombstone", f.pos)
        each(run, function(m) call("ui", "toast", m, m == p and "You are down. A friend's hits break your tombstone." or (f.name or "A friend") .. " is down: hit the tombstone to raise them.", "bad") end)
    elseif run.state == "play" then lose(run)
    else game.after(2, function() if of[p] == run and run.state == "won" then each(run, function(m) call("player", "rise", m) end) end end) end    -- won: nobody has to stay down
    return true
end

-- ---- kills, the end ---------------------------------------------------------------------------------------------------------------------------
local function place_run(place) local s = type(place) == "string" and tonumber(string.match(place, "^dungeon:(%d)$")) return s and runs[s] end
F.on("ko", function(f)
    local d = f.dungeon
    local run = d and place_run(f.place)
    if not run then return end
    run.kills += 1
    each(run, function(p)
        call("quests", "bump", p, "kill", 1, {race = run.data.race, rank = d.rank, unit = f.unit, fighter = d.fighter, mode = run.depth > 0 and "deep" or "dungeon", theme = run.theme})
        if d.rank == "boss" then
            call("quests", "bump", p, "boss", 1, f.unit)
            call("hud", "boss", p, nil)
        end
    end)
end)
local function win(run)
    run.state = "won"
    run.gate_open = 0
    run.clear_ticks = run.ticks
    run.in_time = run.clock > 0 and run.ticks <= run.clock
    local g = run.plan.gate
    cue(run, "gate", run.gate_at)
    cue(run, "victory")
    -- The way out: light in the gate and on the ground before it.
    local ops, mid, mat = {}, {x = g.x, z = g.z}, 26
    if not g.low then Build.put(ops, "gate_glow", mid.x - g.out.x * 5, mid.z - g.out.y * 5, 0, g.turn) end
    Build.put(ops, "gate_mat", mid.x - g.out.x * mat, mid.z - g.out.y * mat, 0, g.turn)
    Build.place(ops, 1, 9, run.corner)
    local late = run.clock > 0 and (run.in_time and "Cleared in time, " or "Cleared late, ") .. Dungeon.clock_text(run.ticks) .. "." or nil
    note(run, run.depth > 0 and "Depth " .. run.depth .. " cleared" or "Dungeon cleared", late or "The exit gate is open.", "#F6E3A8", 4)
    each(run, function(p)
        call("hud", "set", p, "goal", "Leave through the exit gate with your loot.")
        call("ui", "guide", p, run.gate_at, "The exit gate")
        call("hud", "boss", p, nil)
        call("camera", "far", p, USUAL_FAR)
        call("sound", "music", p, run.theme)
    end)
end
-- What one player takes out of a won floor. Once.
local function pay(run, p)
    if run.paid[p] or run.state ~= "won" then return nil end
    run.paid[p] = true
    local boss, fighters
    for _, s in run.map.spawns do
        if s.room == run.map.chest_room then
            if s.rank == "boss" then boss = s.unit end
            if s.fighter and s.trigger == "idle" then fighters = 1 end
        end
    end
    if run.depth > 0 and run.depth % Deep.cfg().fighter_every == 0 then fighters = Deep.cfg().fighter_chest_rolls end
    local loot = opt("loot")
    if not loot or not loot.finish_dungeon then return {}, {xp = 0, levels = 0} end
    local ok, drops, info = pcall(loot.finish_dungeon, p, {theme = run.theme, floor = run.floor, level = run.level, monster_level = run.monster_level, boss = boss, fighters = fighters, seed = run.seed, seat = table.find(run.seats, p) or 1,
        deep = run.depth > 0 and run.depth or nil, in_time = run.in_time, ticks = run.clear_ticks, week = run.weekly and this_week() or nil, clean = not run.hurt_by_trap and not run.fell, party = run.party})
    if not ok then game.log("dungeon pay: " .. tostring(drops)) return {}, {xp = 0, levels = 0} end
    if run.depth > 0 then call("quests", "bump", p, "deep", run.depth) end
    return drops, info
end
-- Where the party can go on to.
local function onward(run)
    if run.depth > 0 then
        local d = run.depth + 1
        return d <= Deep.cfg().last_depth and party_depth(run.members[1]) >= d and {deep = d} or nil, "Down to Depth " .. d
    end
    if run.floor < #run.data.floor_levels then return {theme = run.theme, floor = run.floor + 1, monster_level = nil}, "Down to floor " .. run.floor + 1 end
    return nil
end
local function summary(run, p)
    local drops, info = pay(run, p)
    if not drops then return end
    local next_floor, text = onward(run)
    local lines = {run.depth > 0 and "The Deep, Depth " .. run.depth .. ", cleared " .. (run.in_time and "in time." or "late.") or run.data.name .. ", floor " .. run.floor .. " cleared."}
    if info.weekly then table.insert(lines, "Your best time of the week: " .. Dungeon.clock_text(run.clear_ticks) .. ".") end
    if run.depth > 0 and info.opened then table.insert(lines, "Depth " .. run.depth + 1 .. " is open to you.") end
    if (info.levels or 0) > 0 then table.insert(lines, "Level up! Visit the Trainer.") end
    local leader = run.members[1] == p
    if next_floor and not leader then table.insert(lines, "Your party's leader decides about the next floor.") end
    result(run, p, {title = "Loot from your run", won = true, lines = lines, loot = drops, numbers = {{"Experience", info.xp or 0}, {"Gold", drops.gold or 0}, {"Monsters", run.kills}},
        buttons = {next_floor and leader and {id = "next", text = text} or {id = "leave", text = "Back to the castle"}, next_floor and {id = leader and "leave" or "stay", text = leader and "Back to the castle" or "Wait for the leader"} or nil},
        done = function(id)
            if of[p] ~= run then return end
            if id == "stay" then return end
            if id == "next" and run.state == "won" then
                each(run, function(m)    -- nobody's loot stays behind
                    pay(run, m)
                    call("ui", "close", m)
                    call("ui", "guide", m, nil)
                    call("ui", "interact", m, nil)
                end)
                begin(run, next_floor)
            else Go.home(p, "done") end
        end})
end
function Dungeon.use(p)
    local run = of[p]
    if not run or run.state ~= "won" or call("ui", "is_open", p) then return false end
    local f = fighter(p)
    if f and f.dead then return false end
    if run.paid[p] then Go.home(p, "done") else summary(run, p) end
    return true
end
function Dungeon.give_up(p) if of[p] then Go.home(p, "gave up") return true end return false end
function Dungeon.run(p) return of[p] end

-- ---- the map ---------------------------------------------------------------------------------------------------------------------------------
local function explore(run)
    each(run, function(p)
        local f = fighter(p)
        local pos = f and f.pos or (game.entity(p) or {}).pos
        if not pos then return end
        local x, y = tile_of(run, pos)
        local k = y * W + x
        if run.asked[p] == k then return end
        run.asked[p] = k
        for ty = max(y - SEE, 0), min(y + SEE, Gen.H - 1) do for tx = max(x - SEE, 0), min(x + SEE, W - 1) do
            if (tx - x) ^ 2 + (ty - y) ^ 2 <= SEE * SEE then run.seen[ty * W + tx + 1] = true end
        end end
        run.redraw = true
    end)
end
function Dungeon.map(p)
    local run = of[p]
    if not run or run.state == "build" then return nil end
    local out = {w = W, h = Gen.H, floor = run.map.floor, seen = run.seen, rooms = {}, tile_m = T, corner = run.corner, players = {}, all = run.state == "won"}
    for i, r in run.map.rooms do out.rooms[i] = {id = r.id, kind = r.kind, rect = r.rect, links = r.links, entered = run.rooms[i].entered, cleared = run.rooms[i].cleared} end
    each(run, function(m)
        local f = fighter(m)
        local pos = f and f.pos or (game.entity(m) or {}).pos
        if pos then
            local x, y = tile_of(run, pos)
            table.insert(out.players, {id = m, x = pos.x, z = pos.z, tx = x, ty = y, dead = f and f.dead, me = m == p, color = COLORS[table.find(run.seats, m) or 1]})
        end
    end)
    local g = run.gate_tile
    if g and (out.all or run.seen[g.y * W + g.x + 1]) then out.gate = {tx = g.x, ty = g.y} end
    out.title = titles(run)
    out.sub = "Monsters level " .. run.monster_level
    return out
end
-- The HUD's little map is 14 by 9 cells.
local function draw_map(run, p)
    local m = Dungeon.map(p)
    if not m then return end
    local cells = {}
    for i = 1, 126 do
        local cx, cy = (i - 1) % 14, (i - 1) // 14
        local n = 0
        for y = cy * 6, cy * 6 + 5 do for x = floor(cx * 6.29), floor(cx * 6.29 + 5.29) do
            local k = y * W + x + 1
            if m.floor[k] == 1 and (m.all or m.seen[k]) then n += 1 end
        end end
        if n > 2 then cells[i] = n > 14 and "#6E6456" or "#4A443C" end
    end
    local function dot(x, y, color) cells[min(floor(y / 6), 8) * 14 + min(floor(x / 6.29), 13) + 1] = color end
    if m.gate then dot(m.gate.tx, m.gate.ty, "#E8B84A") end
    for _, q in m.players do if not q.me then dot(q.tx, q.ty, q.dead and "#8A8A8A" or q.color) end end
    for _, q in m.players do if q.me then dot(q.tx, q.ty, "#FFFFFF") end end
    call("hud", "set", p, "map", {w = 14, h = 9, cells = cells, label = m.sub})
end

-- ---- fire light and firm ground -----------------------------------------------------------------------------------------------------------------
-- A picture shows sixteen lights, the fight has up to eight: the fires nearest to somebody get the others.
local FIRES, FIRE_NEAR = 6, 15
local function firelight(run)
    local list = {}
    for i, q in run.plan.fires do
        local x, z, near = run.corner.x + q.x, run.corner.z + q.z, FIRE_NEAR
        -- a burning one is kept a little longer: no flicker between two that are as far
        if run.lit[i] then near += 2 end
        each(run, function(p)
            local f = fighter(p)
            if f then near = min(near, math.sqrt((f.pos.x - x) ^ 2 + (f.pos.z - z) ^ 2) - (run.lit[i] and 1.5 or 0)) end
        end)
        if near < FIRE_NEAR then table.insert(list, {i = i, near = near}) end
    end
    table.sort(list, function(a, b) return a.near < b.near end)
    local keep = {}
    for k = 1, min(#list, FIRES) do keep[list[k].i] = true end
    for i, id in run.lit do if not keep[i] then game.unmark(id) run.lit[i] = nil end end
    for i in keep do
        if not run.lit[i] then
            local q = run.plan.fires[i]
            run.lit[i] = game.light({x = run.corner.x + q.x, y = q.y, z = run.corner.z + q.z}, 7, {color = run.look.glow, strength = 1.5, flicker = 0.25})
        end
    end
end
-- Whoever is thrown or steps over a low wall stands in the room again; so does who leapt into a brazier and cannot move.
local STUCK = 12
local function firm(run)
    local map = run.map
    each(run, function(p)
        local f = fighter(p)
        if not f then return end
        local x, z = f.pos.x, f.pos.z
        local lx, lz = (x - run.corner.x) / T, (z - run.corner.z) / T
        local function on(a, b)
            local tx, ty = floor(a), floor(b)
            return tx >= 0 and ty >= 0 and tx < W and map.floor[ty * W + tx + 1] == 1
        end
        local good = run.stood[p]
        if not good then
            good = {x = x, y = 0, z = z, was = {x = x, z = z}, held = 0}
            run.stood[p] = good
        end
        if on(lx, lz) then
            local free = f.pos.y < 0.3 and not run.blocked(x, z, 0.3)
            if free then good.x, good.z = x, z end
            local still = not free and f.stick and not f.act and math.abs(x - good.was.x) + math.abs(z - good.was.z) < 0.01
            good.held = still and good.held + 1 or 0
            good.was.x, good.was.z = x, z
            if good.held < STUCK then return end
            good.held = 0
            -- pressed against a thing's side is not stuck in it
            for _, y in {0.8, 1.4} do for dx = -0.25, 0.25, 0.25 do for dz = -0.25, 0.25, 0.25 do
                if game.voxel({x = x + dx, y = f.pos.y + y, z = z + dz}) then F.warp(f, {x = good.x, y = 0, z = good.z}) return end
            end end end
        elseif not (on(lx + 0.3, lz) or on(lx - 0.3, lz) or on(lx, lz + 0.3) or on(lx, lz - 0.3)) then F.warp(f, {x = good.x, y = 0, z = good.z}) end
    end)
end

-- ---- every tick --------------------------------------------------------------------------------------------------------------------------------
local function play(run)
    local beat = game.tick()
    explore(run)
    firm(run)
    if beat % 8 == 0 then firelight(run) end
    if run.state == "play" and beat % 2 == 0 then
        for _, state in run.rooms do
            if not state.cleared then
                each(run, function(p)
                    local f = fighter(p)
                    if not f or f.dead then return end
                    local x, y = tile_of(run, f.pos)
                    -- a room a tick: ten monsters at once would be felt
                    if not state.filled and run.filled_at ~= beat and Gen.has(state.near, x, y) then run.filled_at = beat fill(run, state) end
                    if not state.entered and Gen.has(state.inner, x, y) then wake(run, state) end
                end)
                if state.entered and room_done(run, state) then
                    state.cleared = true
                    if state.data.id == run.map.chest_room then win(run)
                    elseif #state.monsters > 0 then cue(run, "room_cleared", spot(run, Gen.center(state.data.rect))) end
                end
            end
        end
    end
    if run.state == "won" then
        if run.gate_open and run.gate_open < 45 and run.bars then
            run.gate_open += 1
            local e = game.entity(run.bars.id)
            if e then game.move(run.bars.id, {x = e.pos.x, y = -3 * run.gate_open / 45, z = e.pos.z}) end
        end
        if beat % 6 == 0 then
            each(run, function(p)
                local f = fighter(p)
                local near = f and not f.dead and U.dist(f.pos, run.gate_at) <= REACH
                if near ~= (run.asked["use" .. p] or false) then
                    run.asked["use" .. p] = near
                    call("ui", "interact", p, near and (run.paid[p] and "Back to the castle" or "Leave with your loot") or nil)
                end
            end)
        end
    end
    if run.clock > 0 then
        if run.state == "play" then run.ticks += 2 end
        if beat % 15 == 0 then
            local left = run.clock - run.ticks
            local lines = {{"Sand left: " .. Dungeon.clock_text(left), left <= Deep.cfg().clock_warn_ticks and "#FF6A5A" or "#F6E3A8"}}
            for _, c in run.curses do table.insert(lines, {c.name, "#C88AE8"}) end
            each(run, function(p) call("hud", "set", p, "side", lines) end)
            if left < 0 and not run.sand_said then
                run.sand_said = true
                say(run, "The sand has run out. Clear the floor late: the chest still pays.", "bad")
            end
        end
    end
    if not run.roamed or run.roamer and not run.hunting then roam(run) end
    traps(run)
    if run.state == "lost" and beat >= run.show and beat % 20 == 0 then fallen(run) end
    if run.state ~= "lost" and beat % 10 == 0 then each(run, function(p) draw_map(run, p) end) end
end
function Dungeon.tick()
    local busy = false    -- one place is built at a time: 64 edits a tick are all there is
    for s = 1, SLOTS do
        local run = runs[s]
        if run then
            if run.state == "build" then
                if not busy then busy = work(run) or busy end
            else play(run) end
        end
    end
end

-- ---- coming and going ------------------------------------------------------------------------------------------------------------------------------
local Place = {}
-- May a friend of q still come down?
function Place.open(q)
    local run = of[q]
    if not run or run.state ~= "build" and run.state ~= "play" then return "That floor is over. Wait for the next one." end
    return #run.members < 4 and "" or "Four are down there already."
end
-- A latecomer lands beside a friend who stands; the floor stays as strong as it was made.
local function follow(run, p)
    table.insert(run.members, p)
    if not table.find(run.seats, p) then table.insert(run.seats, p) end
    of[p] = run
    if run.state == "build" then call("player", "lock", p, true) game.after(0, function() if of[p] == run and run.state == "build" then game.ui_set(p, "fade", 1) end end) return true end
    local at = spot(run, run.map.start_tiles[1])
    each(run, function(m) local f = m ~= p and fighter(m) if f and not f.dead then at = {x = f.pos.x, y = 0, z = f.pos.z} end end)
    seat(run, p, at)
end
function Place.enter(party, o)
    if o.follow then return follow(of[o.follow], party.leader) end
    o = plain(o)
    local slot
    for s = 1, SLOTS do if not runs[s] then slot = s break end end
    local shut = o.deep and not o.test and o.deep > party_depth(party.members[1])
    if not slot or shut then
        for _, p in party.members do
            call("ui", "toast", p, shut and "That Depth is not open to all of you." or "Every stair is taken: eight parties are below. Wait a moment.", "bad")
            Go.home(p, "full")
        end
        return
    end
    local run = {slot = slot, place = "dungeon:" .. slot, corner = {x = 300 * slot, y = 0, z = -900}, members = table.clone(party.members), seats = table.clone(party.members), lamps = {}}
    runs[slot] = run
    for _, p in run.members do of[p] = run end
    begin(run, o)
    return true
end
function Place.leave(p, why)
    local run = of[p]
    if not run then return end
    pay(run, p)    -- leaving never loses the loot of a cleared floor
    of[p] = nil
    unlight(run, p)
    table.remove(run.members, table.find(run.members, p) or 0)
    if why ~= "gone" and game.entity(p) then
        call("player", "lock", p, false)
        local f = fighter(p)
        if f then F.renew(f) end
        for _, k in {"map", "side", "goal", "place"} do call("hud", "set", p, k, nil) end
        call("hud", "boss", p, nil)
        call("ui", "guide", p, nil)
        call("ui", "interact", p, nil)
    end
    if #run.members == 0 then
        run.state = "gone"
        clear_things(run)
        F.arena(run.place, nil)
        runs[run.slot] = nil
        Build.empty(run.corner, nil, true)
        return
    end
    -- the last one standing left the fallen behind
    local up = false
    each(run, function(m) local t = fighter(m) if t and not t.dead then up = true end end)
    if up then return end
    if run.state == "play" then lose(run)
    elseif run.state == "won" then each(run, function(m) call("player", "rise", m) end) end    -- nobody is left to raise them, and the loot waits
end
function Dungeon.start()
    Go.register("dungeon", Place)
    if opt("player") and opt("player").on_fall then opt("player").on_fall(on_fall) end
end
function Dungeon.control(p, name, down) if down and name == "use" then Dungeon.use(p) end end
return Dungeon
