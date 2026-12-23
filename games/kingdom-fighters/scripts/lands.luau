-- world: none
-- The Open World: six lands and their gods' arenas (world_runner.gd, world_mode.ts). Everybody who is out in a land shares it: camps sleep until
-- somebody comes near, a beaten field boss lights a brazier for each who was there, four braziers open the god's gate.
--   Go.to(p, "lands", {land = "scrapmoor"}) or {land = ..., arena = true, region = the arena's id} (the god); without a land: the one that suits the level.
--   Lands.list(p) -> {{id, name, levels, open, lit = {4 booleans}, bosses = {{id, name, beaten}}, god, last}} for the gate; Lands.rewind(p, land, boss or nil) for the Timeline Manager.
--   Lands.map(p) -> {name, x, z (north west corner), cell = 2, w = 100, h = 100, rows, seen(x, z), marks = {{x, z, kind, label, done, n, unit, hard, ready}}, me = {x, z}}; nil when p is not out.
--   Lands.bounties(p) -> {title, jobs = {{text, gold, ready, claimed}}}; Lands.claim(p, i).
local U = require("units")
local DB = require("db")
local Party = require("party")
local Lands = {}
local ORDER = {"scrapmoor", "barrowfields", "warcamp", "deepmoss", "ember_marches", "cinderspine"}
local PACKS = {cook = {5, 1}, gambling = {6, 1}, smithy = {4, 2}, bomb_shed = {5, 1, 1}, pig_pen = {4, 1}, warband = {5, 2}, blood_pit = {5, 2}, war_forge = {4, 2, 1}, drum_hall = {5, 1, 1}, wolf_pen = {4, 2},
    stew_pit = {4, 2}, toll_bridge = {5, 1, 1}, quarry = {4, 2}, moss_farm = {5, 1}, bone_den = {4, 1, 1}}
local PURPOSE = {cook = "The cook's camp", gambling = "The gambling den", smithy = "The scrap smithy", bomb_shed = "The bomb shed", pig_pen = "The pig pen"}
local BOSS = {snaggle = "Snaggle the Pit Queen", fenwick = "Old Fenwick", gutrot = "Gutrot the Cart Baron", mazka = "Mazka Flamecaller"}
-- The lands are two thirds of the original's size, so what is seen from afar is a little nearer too.
local SPAWN, FAR, FAR_TICKS, WAKE, SIGHT, USE, AGAIN, MAX = 32, 45, 600, 12, 10.5, 2.75, 600, 40
local WIDE = 4                           -- the camera steps back this far before a boss
local ASLEEP, SPAWNING, HERE, CLEARED = 0, 1, 2, 3
-- The hour and the air of each land and arena.
local LIGHT = {
    scrapmoor = {16.6, {fog_m = 150, horizon_colour = "#e8a868", sky_colour = "#7d8fb0", ambient = .9, sun_strength = 1.3, sun_colour = "#ffd09a", exposure = 1.08, saturation = 1.08}},
    barrowfields = {16.2, {fog_m = 55, horizon_colour = "#8a93b0", sky_colour = "#5b6488", ambient = .85, sun_strength = .85, sun_colour = "#d4dcf4", exposure = 1.12, saturation = 1}},
    warcamp = {15.4, {fog_m = 110, horizon_colour = "#d97a54", sky_colour = "#8c5a58", ambient = 1, sun_strength = 1.05, sun_colour = "#ffdcc0", exposure = 1, saturation = .9}},
    deepmoss = {13.5, {fog_m = 60, horizon_colour = "#5d8c94", sky_colour = "#37566c", ambient = .9, sun_strength = .6, sun_colour = "#c8e4dc", exposure = 1.08, saturation = .9, glow = 1.6}},
    ember_marches = {15.6, {fog_m = 90, horizon_colour = "#a8452a", sky_colour = "#5a343a", ambient = 1.2, ambient_colour = "#c8b4b4", sun_strength = 1, sun_colour = "#ffc8a8", exposure = 1.1, saturation = .95, glow = 1.6}},
    cinderspine = {12.5, {fog_m = 95, horizon_colour = "#c4ccd8", sky_colour = "#7f92b0", ambient = .7, sun_strength = .95, sun_colour = "#e8f0ff", exposure = .98, saturation = .95}},
}
local MOTES = {scrapmoor = "ld_fireflies", barrowfields = "ld_wisps", warcamp = "ld_ash", deepmoss = "ld_spores", ember_marches = "ld_embers", cinderspine = "ld_snow"}
local COLORS = {scrapmoor = {"#6b5038", "#4f6239", "#304f54"}, barrowfields = {"#6b5d55", "#4d5a50", "#1a2933"}, warcamp = {"#9c573a", "#6e5a3c", "#541f21"}, deepmoss = {"#676d75", "#356549", "#1c3c4c"}, ember_marches = {"#6c3f2d", "#4a4043", "#db4c17"}, cinderspine = {"#544c52", "#85858d", "#9cd0ea"}}
local WILD = "#17141A"
local function opt(name) local ok, m = pcall(require, name) return ok and type(m) == "table" and m or nil end
local F, Foes, AI, Boss, S, Loot, Q, UI, Hud, Snd, Fx, Look, Player, Go, Cam
local runs, out, tick = {}, {}, 0        -- runs[region id], out[p] = {run, ...}

-- ---- what a land is
local places = {}
local function place_of(id)
    local d = places[id]
    if not d then d = require("land_" .. id) places[id] = d end
    return d
end
local function region(id) return DB.get("world/regions/" .. id) end
local function short(ref) return string.match(ref, "([%w_]+)$") end
local function unit_name(r, b) return r.boss_names and r.boss_names[b] or BOSS[b] or (DB.get("units/" .. r.unit_prefix .. b) or {}).display_name or b end
local function camp_name(r, purpose) return r.purpose_names and r.purpose_names[purpose] or PURPOSE[purpose] or "The camp" end
-- Rattletown is the goblins' own: the data gives its name to every land without another.
local function board_name(run) return run.id ~= "scrapmoor" and string.find(run.r.board_name, "Rattletown") and "Outpost bounty board" or run.r.board_name end
local function lower(s) return string.lower(string.sub(s, 1, 1)) .. string.sub(s, 2) end
local plain = {}                         -- marks of a player without a sheet
local function flags(p)
    local c = S and S.char and S.char(p)
    if c then c.flags = c.flags or {} return c.flags end
    plain[p] = plain[p] or {}
    return plain[p]
end
local function flag(p, k, v) flags(p)[k] = v if S and S.touch then S.touch(p) end end
local function has(p, id) return (tonumber(flags(p)["world_boss_" .. id]) or 0) > 0 end
local function level_of(p) local c = S and S.char and S.char(p) return c and c.level or 1 end
local function lit(p, r) local n = 0 for _, b in r.boss_camps do if has(p, b) then n += 1 end end return n end
local function bump(p, what, n, detail) if Q and Q.bump then Q.bump(p, what, n or 1, detail) end end
local function say(p, text, kind) if UI and UI.toast then UI.toast(p, text, kind) else game.tell(p, text) end end
local function all(run, text, kind) for p in run.men do say(p, text, kind) end end
local function man(p) return Player and Player.fighter and Player.fighter(p) or F and F.of(p) end
local function pos_of(p) local f = man(p) return f and f.pos or (game.entity(p) or {}).pos end
local function up(p) local f = man(p) return not f or not f.dead end
local function ground(x, z, y) return game.ground(x, z) or y or 0 end

function Lands.suits(level)
    local pick = ORDER[1]
    for _, id in ORDER do if region(id).levels.x <= level then pick = id end end
    return pick
end
function Lands.is_open(p, id) return id == ORDER[1] or region(id).levels.x <= level_of(p) end
function Lands.list(p)
    local list, last = {}, flags(p).world_last
    for i, id in ORDER do
        local r = region(id)
        local god = DB.ref(region(short(r.arena)).god)
        local x = {id = id, name = r.name, levels = {r.levels.x, r.levels.y}, open = Lands.is_open(p, id), suits = id == Lands.suits(level_of(p)), last = tonumber(last) == i, race = place_of(id).race, dungeon = r.theme,
            god = {id = god.id, name = god.display_name, beaten = has(p, god.id)}, gate = r.gate_name, lit = {}, bosses = {}}
        for k, b in r.boss_camps do x.lit[k] = has(p, b) table.insert(x.bosses, {id = b, name = unit_name(r, b), beaten = x.lit[k]}) end
        table.insert(list, x)
    end
    return list
end
-- The hourglass: one yard, or the whole land, stands again. The god's fall is kept.
function Lands.rewind(p, id, boss)
    local r = region(id)
    if not r or not r.boss_camps then return false end
    for _, b in r.boss_camps do if boss == nil or boss == b then flag(p, "world_boss_" .. b, nil) end end
    return true
end

-- ---- where one may stand
local function letter(run, x, z)
    local i, j = math.floor((x - run.d.x + 100) / 2) + 1, math.floor((z - run.d.z + 100) / 2) + 1
    local row = run.d.rows[j]
    return row and i >= 1 and i <= 100 and string.sub(row, i, i) or " "
end
local function open_at(run, x, z)
    if run.arena then return U.dist({x = x, z = z}, run.c) < 22 end
    local c = letter(run, x, z)
    return c == "." or c == "="
end
-- A free place near `at`: open, level with it, not in a tent.
local function spot(run, at, r0, r1, tries)
    for _ = 1, tries or 12 do
        local a, r = math.random() * 6.283, U.lerp(r0, r1, math.random())
        local x, z = at.x + math.cos(a) * r, at.z + math.sin(a) * r
        if open_at(run, x, z) then
            local y = ground(x, z, at.y)
            if math.abs(y - at.y) < .6 + r * .08 then return {x = x, y = y + .02, z = z} end
        end
    end
    return {x = at.x, y = ground(at.x, at.z, at.y) + .02, z = at.z}
end
local function nearest(run, at, standing)
    local best, bd = nil, math.huge
    for p in run.men do
        local q = pos_of(p)
        if q and (not standing or up(p)) then
            local d = U.dist(q, at)
            if d < bd then best, bd = p, d end
        end
    end
    return best, bd
end

-- ---- things that stand about: chests, flames, banners, people
local function thing(run, model, pos, yaw, scale)
    local ok, id = pcall(game.spawn, {kind = "ld", name = "", pos = pos, yaw = yaw or 0, model = model, scale = scale})
    if not ok then return nil end
    run.things[id] = true
    return id
end
local function unthing(run, id) if id then run.things[id] = nil if game.entity(id) then game.remove(id) end end end
local function swap(run, t, key, model, pos)
    if t[key .. "_is"] == model then return end
    unthing(run, t[key])
    t[key .. "_is"], t[key] = model, model and thing(run, model, pos) or nil
end
local function person(run, name, pos, yaw, label)
    local ok, id = pcall(game.spawn, {kind = "folk", name = label or "", pos = pos, yaw = yaw or 90, rig = "human"})
    if not ok then return nil end
    run.things[id] = true
    if Look and Look.npc then pcall(Look.npc, id, name) end
    return id
end

-- ---- soldiers. Making one costs a moment, so a pack comes in one after the other.
local function level_at(run, rank, at, hard)
    local base, band = run.level, run.r.levels
    -- The further from the castle's gate, the stronger, within the land's band.
    if at and not run.arena then base += math.floor(U.dist(at, run.d.gate) / 75 + .3) - 1 end
    base = U.clamp(base, band.x, band.y)
    if rank == "boss" then return U.clamp(run.level + run.r.boss_level_offset, 1, 30) end
    local theme = DB.get("dungeons/themes/" .. run.r.theme)
    return U.clamp(base + (theme and theme.rank_level_offset and theme.rank_level_offset[rank] or 0) + (hard and run.r.hard_level_bonus or 0), 1, 30)
end
local function queue(run, group, list) for _, o in list do table.insert(run.queue, {group = group, o = o}) end end
local function living(group) local n = 0 for _, f in group.foes do if not f.dead and not f.gone then n += 1 end end return n end
local function put_away(run, group)
    for i = #run.queue, 1, -1 do if run.queue[i].group == group then table.remove(run.queue, i) end end
    for _, f in group.foes do
        if f.foes then f.foes.put_away = true end
        if Foes then Foes.remove(f) end
    end
    group.foes, group.state, group.far, group.awake = {}, ASLEEP, 0, false
    if group.folk then for _, m in group.folk do unthing(run, m.id) end group.folk = nil end
end
local function wake(run, group, by)
    if group.awake then return false end
    group.awake = true
    local f = by and man(by)
    for _, m in group.foes do
        if not m.dead then
            if m.dormant == true then m.dormant = false end
            if AI and f then AI.provoke(m, f) end
        end
    end
    return true
end
local function spawn(run, x)
    local o, g = x.o, x.group
    o.place, o.party, o.dormant, o.pack = run.id, run.party, o.dormant ~= false, g.foes
    local ok, f = pcall(o.arena and Foes.boss or Foes.spawn, o)
    if not ok then game.log("lands: " .. tostring(f)) return end
    f.lands = g
    table.insert(g.foes, f)
    if g.awake then g.awake = false wake(run, g, nearest(run, o.pos, true)) end
end
local function crowd(run) local n = #run.queue for _, f in F.list(run.id) do if not f.dead and not f.player then n += 1 end end return n end

local FOLK = {cook = 2, warband = 2, stew_pit = 2, ossuary = 2, vigil = 2, reliquary = 2, sun_shrine = 2, charnel = 2, toll_bridge = 2, blood_pit = 2, hoard_cairn = 2, quarry = 2, moss_farm = 2, war_forge = 2, gambling = 2}
local function camp_in(run, k, c)
    if c.boss then
        local at = {x = c.x, y = c.y, z = c.z}
        c.state, c.foes = SPAWNING, {}
        queue(run, c, {{race = run.d.race, unit = run.r.unit_prefix .. c.boss, level = level_at(run, "boss"), pos = at, arena = {pos = at, radius = 13}, yaw = math.pi / 2, xp = 100}})
        return
    end
    local pack, list = run.r.packs and run.r.packs[c.purpose] or PACKS[c.purpose], {}
    for i, rank in {"grunt", "champion", "elite"} do
        local n = pack[rank] or pack[i] or 0
        if i == 1 then n += n * 35 * (run.party - 1) // 100 end
        for j = 1, n do table.insert(list, {race = run.d.race, unit = rank, level = level_at(run, rank, c, c.hard), pos = spot(run, c, 2.2, 5.2), variant = #list, archer = i == 1 and j == 2, yaw = math.random() * 6.283}) end
    end
    if c.fighter then table.insert(list, {race = run.d.race, fighter = c.fighter, level = level_at(run, "fighter", c, c.hard), pos = spot(run, c, 1, 2.5), yaw = math.pi / 2}) end
    c.state, c.foes = SPAWNING, {}
    queue(run, c, list)
    -- Those who live here do their work while the soldiers sleep, and run when somebody comes.
    if run.r.civilians then
        c.folk = {}
        for i = 1, FOLK[c.purpose] or 1 do
            local at = spot(run, {x = c.x, y = c.y, z = c.z - 3}, 1.5, 4.5)
            table.insert(c.folk, {id = person(run, run.r.civilian_figure, at, math.random(0, 359)), at = at, tent = {x = c.x + (k % 2 == 0 and 6 or -6), y = c.y, z = c.z - 4}})
        end
    end
end
local function folk(run, c, near, d)
    if not c.folk then return end
    local r = run.r
    for _, m in c.folk do
        if m.id and not m.away and near and U.dist(pos_of(near), m.at) < 10 then
            m.away = game.time()
            if game.float_text then game.float_text(m.id, r.civilian_cry, {color = "#ECDFC4", size = 20}) end
            pcall(game.set_movement, {walk = 5, run = 5, jump = 0}, m.id)
            pcall(game.walk_to, m.id, m.tent, {later = true})
        elseif m.id and m.away and not m.hid and game.time() - m.away > 1.6 then m.hid = true game.hide(m.id)
        elseif m.id and m.hid and d > 19 and c.state == HERE and not c.awake then m.away, m.hid = nil, nil game.move(m.id, m.at) game.show(m.id) end
    end
end

-- ---- what is won
local function chest_look(run, c)
    local kind = (c.boss or c.god) and "ld_chest_boss" or "ld_chest"
    swap(run, c, "box", c.taken and kind .. "_open" or kind, c.chest)
end
local function cleared(run, c)
    c.state, c.cleared_at = CLEARED, game.time()
    if not c.taken then c.ready = true end
    local r = run.r
    if c.god then
        local god = DB.ref(r.god)
        for p in run.men do
            local first = not has(p, god.id)
            flag(p, "world_boss_" .. god.id, 1)
            bump(p, "world_gods", 1, {god = god.id})
            bump(p, "god", 1, {god = god.id})
            if first and god.title ~= "" then say(p, "You are now " .. god.title .. ".", "gold") end
            if Hud then Hud.boss(p, nil) end
        end
        swap(run, run, "portal", "ld_portal_" .. run.d.race, {x = run.c.x, y = run.c.y, z = run.c.z + 20.5})
        return
    end
    if c.boss then
        for p in run.men do
            if U.dist(pos_of(p) or c, c) < FAR then
                flag(p, "world_boss_" .. c.boss, 1)
                bump(p, "world_bosses", 1, {boss = c.boss, land = run.id})
                bump(p, "boss", 1, {boss = r.unit_prefix .. c.boss, land = run.id})
                say(p, unit_name(r, c.boss) .. " is down. Its flame burns in the clearing.", "gold")
                if lit(p, r) == 4 then say(p, "Four flames open the gate: the " .. r.gate_name .. " stands open.", "gold") end
            end
            if Hud then Hud.boss(p, nil) end
        end
    else
        for p in run.men do if U.dist(pos_of(p) or c, c) < FAR then bump(p, "world_camps_cleared", 1, {land = run.id, purpose = c.purpose, fighter = c.fighter ~= nil}) say(p, "Camp cleared. Its chest is ready.", "good") end end
        if c.fighter then run.fighters = (run.fighters or 0) + 1 end
    end
end
local function open_chest(run, p, k, c)
    c.ready, c.taken = false, true
    chest_look(run, c)
    if Snd and Snd.cue then Snd.cue("chest_open", c.chest) end
    if Fx and Fx.at then Fx.at("chest", c.chest) end
    local r, mates = run.zone, Party.of(p).members
    for q in run.men do
        if q == p or table.find(mates, q) or U.dist(pos_of(q) or run.d, c) < 40 then
            local text = ""
            if Loot and Loot.chest then
                local ok, drops = pcall(Loot.chest, q, {source = c.god and "god" or c.boss and "boss" or "camp", region = run.id, camp = k, level = run.level, monster_level = run.level, fighter_camp = c.fighter ~= nil, hard = c.hard, boss = c.boss and run.r.unit_prefix .. c.boss or c.god})
                if ok then text = drops.text or "" else game.log("lands chest: " .. tostring(drops)) end
            end
            say(q, "Chest opened: " .. (text ~= "" and text or "empty"), "gold")
        end
    end
end

-- ---- bounties
local function roll_bounties(run)
    local r, plain_camps, fighter, jobs, pool = run.r, {}, nil, {}, {}
    for k, c in run.camps do if not c.boss then if c.fighter then fighter = k else table.insert(plain_camps, k) end end end
    local gold = r.bounty_gold_per_level * run.level
    local k = plain_camps[math.random(#plain_camps)]
    table.insert(jobs, {kind = "clear_camp", camp = k, gold = gold, text = "Clear " .. lower(camp_name(r, run.camps[k].purpose))})
    if fighter then table.insert(pool, {kind = "beat_fighter", camp = fighter, gold = gold, text = "Beat the Fighter at " .. lower(camp_name(r, run.camps[fighter].purpose))}) end
    table.insert(pool, {kind = "light_mast", gold = gold, text = "Climb the Beacon Mast"})
    table.insert(pool, {kind = "patrols", count = 2, gold = gold, text = "Break 2 patrols"})
    local b = r.boss_camps[math.random(4)]
    table.insert(pool, {kind = "field_boss", boss = b, gold = gold * 3, text = "Beat " .. unit_name(r, b)})
    while #jobs < r.bounty_count and #pool > 0 do table.insert(jobs, table.remove(pool, math.random(#pool))) end
    return jobs
end
local function job_done(run, p, j)
    if j.kind == "light_mast" then return run.mast == true elseif j.kind == "patrols" then return run.broken >= j.count end
    if j.kind == "field_boss" then return run.fallen[j.boss] == true end
    return run.camps[j.camp].won == true
end
function Lands.bounties(p)
    local o = out[p]
    if not o or o.run.arena then return nil end
    local jobs = {}
    for i, j in o.run.jobs do table.insert(jobs, {text = j.text, gold = j.gold, ready = job_done(o.run, p, j) and not o.claimed[i], claimed = o.claimed[i] == true}) end
    return {title = board_name(o.run), jobs = jobs}
end
function Lands.claim(p, i)
    local o = out[p]
    local j = o and o.run.jobs and o.run.jobs[i]
    if not j or o.claimed[i] or not job_done(o.run, p, j) then return false end
    o.claimed[i] = true
    local text = "+" .. j.gold .. " gold"
    if Loot and Loot.chest then
        local ok, drops = pcall(Loot.chest, p, {source = "bounty", region = o.run.id, level = o.run.level, monster_level = o.run.level, gold = j.gold, index = i})
        if ok then text = drops.text else game.log("lands bounty: " .. tostring(drops)) end
    end
    bump(p, "world_bounties", 1, {land = o.run.id})
    say(p, "Bounty paid: " .. text, "gold")
    return true
end
local function board(p)
    local b = Lands.bounties(p)
    if UI and UI.has and UI.has("bounties") then UI.open(p, "bounties") return end
    local lines, choices, picks = {}, {}, {}
    for i, j in b.jobs do
        table.insert(lines, j.text .. ": " .. (j.claimed and "paid" or j.gold .. " gold and a jewel" .. (j.ready and ". Done!" or "")))
        if j.ready then table.insert(choices, "Claim: " .. j.text) table.insert(picks, i) end
    end
    table.insert(choices, "Close")
    if UI and UI.ask then UI.ask(p, b.title, table.concat(lines, "\n"), choices, function(n) if picks[n] then Lands.claim(p, picks[n]) end end) else say(p, table.concat(lines, ", ")) end
end

-- ---- the life of an outing
local function pick_hard(run)
    local plain_camps = {}
    for _, c in run.camps do if not c.boss then table.insert(plain_camps, c) end end
    for _ = 1, run.r.hard_camps do
        local c = table.remove(plain_camps, math.random(#plain_camps))
        c.hard = true
        thing(run, "ld_hard_banner", {x = c.x, y = c.y, z = c.z - 5})
    end
end
local function open_run(id, arena, level, party)
    local zone = region(id)
    local r = arena and region(short(zone.arena)) or zone
    local d = place_of(id)
    local run = {id = r.id, land = id, r = r, zone = zone, d = d, arena = arena, level = U.clamp(level, zone.levels.x, zone.levels.y), party = U.clamp(party, 1, 4), camps = {}, patrols = {}, queue = {}, things = {}, men = {}, t0 = game.time(), broken = 0, fallen = {}, smoke = {}}
    runs[r.id] = run
    if arena then
        local y = ground(d.x, d.z + 300, .5)
        run.c = {x = d.x, y = y, z = d.z + 300}
        run.spawn, run.gate = {x = d.x, y = y, z = d.z + 317}, {x = d.x, y = y, z = d.z + 320.5}
        local god = DB.ref(r.god)
        run.camps[1] = {god = god.unit, x = run.c.x, y = y, z = run.c.z, chest = {x = run.c.x, y = y, z = run.c.z + 9}, state = ASLEEP, foes = {}, far = 0}
        return run
    end
    run.spawn, run.gate = d.spawn, d.gate
    local roster = Foes and Foes.roster(d.race) or {}
    local given = false
    for _, c in d.camps do
        local lead = c.purpose == zone.fighter_camp and not given and #roster > 0
        given = given or lead
        table.insert(run.camps, {purpose = c.purpose, x = c.x, y = c.y, z = c.z, chest = {x = c.x, y = c.y, z = c.z - 3.4}, state = ASLEEP, foes = {}, far = 0, fighter = lead and roster[math.random(#roster)] or nil})
    end
    pick_hard(run)
    for i, y in d.yards do table.insert(run.camps, {boss = y.boss, index = i, x = y.x, y = y.y, z = y.z, chest = y.chest, flame = y.flame, state = ASLEEP, foes = {}, far = 0}) end
    for _, c in run.camps do chest_look(run, c) end
    for i, loop in d.loops do
        if i > zone.patrol_count then break end
        local way = {d.hub}
        for _, q in loop do table.insert(way, q) end
        for j = #loop - 1, 1, -1 do table.insert(way, loop[j]) end
        run.patrols[i] = {way = way, leg = 2, at = {x = loop[1].x, y = loop[1].y, z = loop[1].z}, state = ASLEEP, foes = {}, far = 0}
    end
    run.ambush = {state = ASLEEP, foes = {}, far = 0, due = game.time() + U.s(zone.ambush_after_ticks), fighter = roster[math.random(math.max(#roster, 1))]}
    run.jobs = roll_bounties(run)
    local o = d.outpost
    person(run, "quartermaster", d.quartermaster, 90, "Quartermaster")
    for _, f in {{"folk_farrier", -5, 4.6}, {"folk_healer", 1.6, 4.4}, {"folk_farmer", 5.4, 5}} do person(run, f[1], {x = o.x + f[2], y = ground(o.x + f[2], o.z + f[3], o.y), z = o.z + f[3]}, -90) end
    if zone.civilians then
        run.kids = {}
        for i = 1, 2 do table.insert(run.kids, person(run, zone.civilian_figure .. "_kid", {x = o.x - 6, y = o.y, z = o.z + i}, 0)) end
    end
    return run
end
local function close_run(run)
    if runs[run.id] ~= run then return end
    runs[run.id] = nil
    for _, g in run.camps do put_away(run, g) end
    for _, g in run.patrols do put_away(run, g) end
    if run.ambush then put_away(run, run.ambush) end
    if Foes then Foes.clear(run.id) end
    if Loot and Loot.clear then Loot.clear(run.id) end
    for id in run.things do if game.entity(id) then game.remove(id) end end
end
local function put(run, p, at, i)
    local x, z = at.x + ((i or 1) - 1) % 4 * 1.3 - .6, at.z + math.floor(((i or 1) - 1) / 4) * 1.2
    local pos = {x = x, y = ground(x, z, at.y) + .05, z = z}
    local f = man(p)
    if f and F.enter then F.enter(f, run.id, pos) else game.move(p, pos) end
    if out[p] then out[p].last = pos end
end
local function brief(run, p) return {run = run, claimed = {}, seen = {}, hud = {}} end

-- The figures of the land's soldiers, and of its bosses or its god, are read behind the dark.
local function want(run)
    if not (Look and Look.want) then return end
    local race = run.d.race
    if run.arena then Look.want(DB.ref(run.r.god).unit) else Look.want(race .. "_grunt", race .. "_grunt_bow", race .. "_champion", race .. "_elite") end
    for _, c in run.camps do if c.boss then Look.want(run.r.unit_prefix .. c.boss) end end
end
function Lands.enter(party, opts)
    local lead = party.leader
    local id = opts.land and region(opts.land) and table.find(ORDER, opts.land) and opts.land or Lands.suits(level_of(lead))
    if not opts.follow and not Lands.is_open(lead, id) then id = Lands.suits(level_of(lead)) end
    local zone = region(id)
    local arena = opts.arena and true or false
    local key = arena and short(zone.arena) or id
    local run = runs[key] or open_run(id, arena, level_of(lead), party.size)
    want(run)
    for i, p in party.members do
        run.men[p] = true
        out[p] = brief(run, p)
        put(run, p, run.spawn, i)
        if man(p) and F.renew then F.renew(man(p)) end
        local l = LIGHT[id]
        game.set_time_of_day(l[1], nil, p)
        game.set_lighting(l[2], p)
        if Snd and Snd.place then Snd.place(p, key) end
        if Hud then
            Hud.set(p, "place", run.r.name)
            Hud.note(p, run.r.name, arena and "The god waits." or ("Levels " .. zone.levels.x .. " to " .. zone.levels.y), nil, 4)
        end
        if Cam then Cam.wide(p, arena and WIDE + 1 or 0) end
        if arena then say(p, run.r.name .. ". The god waits.") else
            flag(p, "world_seen_" .. id, 1)
            flag(p, "world_last", table.find(ORDER, id))
            bump(p, "world_outings", 1, {land = id})
            say(p, zone.name .. ". Follow the paths; M shows the map." .. (place_of(id).race == "skeleton" and " Strike the bones of the fallen, or they rise again." or ""))
        end
    end
    local n = 0
    for _ in run.men do n += 1 end
    run.party = U.clamp(math.max(run.party, n), 1, 4)
end
function Lands.open(q) return out[q] and "" or "Your friend has moved on." end
function Lands.leave(p, why)
    local o = out[p]
    if not o then return end
    out[p] = nil
    o.run.men[p] = nil
    if why ~= "gone" then
        game.set_lighting(nil, p)
        game.set_time_of_day(15.5, nil, p)
        if UI then UI.interact(p, nil) UI.guide(p, nil) end
        if Cam then Cam.wide(p, 0) end
        if Hud then Hud.boss(p, nil) Hud.set(p, "map", nil) Hud.set(p, "side", nil) end
        local f = man(p)
        if f and f.dead and Player and Player.rise then Player.rise(p) end
    end
    if next(o.run.men) == nil then close_run(o.run) return end
    local n = 0
    for _ in o.run.men do n += 1 end
    o.run.party = math.min(n, 4) -- who comes next is as strong, and pays as much, as those who stay deserve
end

-- ---- falling
local function anyone_up(run, but) for p in run.men do if p ~= but and up(p) then return true end end return false end
local function stand_up(run, p)
    local lost = 0
    if not anyone_up(run) then -- nobody is left out there: the chests they won are gone, the hunters go home
        for _, c in run.camps do
            if c.ready and not c.god then c.ready, c.taken, lost = false, true, lost + 1 chest_look(run, c) end
            if c.state == HERE or c.state == SPAWNING then put_away(run, c) end
        end
        for _, g in run.patrols do if g.state == HERE then put_away(run, g) end end
        if run.ambush.state == HERE then put_away(run, run.ambush) run.ambush.due = game.time() + U.s(run.zone.ambush_after_ticks) end
    end
    local list = {p}
    for q in run.men do if q ~= p and not up(q) and (lost > 0 or not anyone_up(run)) then table.insert(list, q) end end
    for i, q in list do
        put(run, q, run.spawn, i)
        if Player then Player.rise(q) end
        if Hud then Hud.boss(q, nil) end
        if Snd and Snd.place then Snd.place(q, run.id) end
        say(q, "You wake at the outpost." .. (lost > 0 and (" The chest" .. (lost > 1 and "s" or "") .. " you left behind " .. (lost > 1 and "are" or "is") .. " gone.") or ""), lost > 0 and "bad" or nil)
    end
end
local function fell(p, f)
    local o = out[p]
    if not o then return false end
    local run = o.run
    if run.arena then
        if not anyone_up(run) then run.wiped = run.wiped or game.time() end
        return true
    end
    say(p, "You fell...", "bad")
    -- A friend may raise the fallen; alone, or when nobody comes, they wake at the outpost.
    local wait = f.tomb and 20 or 3
    local token = {}
    o.down = token
    local function check(left)
        if out[p] ~= o or o.down ~= token or up(p) then return end
        if left <= 0 or not anyone_up(run) and left <= wait - 3 then o.down = nil stand_up(run, p) else game.after(1, function() check(left - 1) end) end
    end
    game.after(1, function() check(wait - 1) end)
    return true
end
-- In a god's arena the phase starts again while tries are left.
local function wiped(run)
    if not run.wiped or game.time() - run.wiped < 3 then return end
    run.wiped = nil
    local c = run.camps[1]
    local f = c.foes[1]
    local again = f and Boss and Boss.retry(f)
    local i = 0
    for p in run.men do
        i += 1
        put(run, p, run.spawn, i)
        if Player then Player.rise(p) end
        local b = f and Boss and Boss.of(f)
        say(p, again and ("The whole party fell. Phase " .. b.phase .. " starts again. Retries left: " .. b.retries .. ".") or "You fell. The god stands. Press X to try again.", again and nil or "bad")
        if not again and Hud then Hud.boss(p, nil) end
    end
    if not again then put_away(run, c) c.state, run.failed = CLEARED, true end
end
local function call_god(run)
    local c, god = run.camps[1], DB.ref(run.r.god)
    c.state, c.foes, run.failed = SPAWNING, {}, false
    queue(run, c, {{race = run.d.race, unit = god.unit, level = level_at(run, "boss"), pos = {x = c.x, y = c.y, z = c.z}, arena = {pos = run.c, radius = 19}, yaw = math.pi / 2, dormant = false}})
end

-- ---- looking after camps, patrols and the ambush, three times a second
local function look_group(run, g, near, d)
    if g.state == SPAWNING then
        for _, x in run.queue do if x.group == g then return end end
        g.state = HERE
    end
    if g.state ~= HERE then return end
    if not g.foes[1] then put_away(run, g) return end
    if living(g) == 0 or g.boss and g.foes[1] and g.foes[1].dead and not (Boss and Boss.of(g.foes[1]) and not Boss.of(g.foes[1]).over) then return "won" end
    if d > FAR then for _, f in g.foes do if not f.dead then local _, e = nearest(run, f.pos) d = math.min(d, e) end end end
    g.far = d > FAR and g.far + 10 or 0
    if g.far >= FAR_TICKS then put_away(run, g) return end
    if not g.awake then
        for _, f in g.foes do if f.dormant == false and not f.dead then return "hit" end end
    end
    return nil
end
-- No more than MAX about at once. A camp left behind that sleeps goes home early when another needs the room; a field boss always comes.
local function room(run, c)
    if crowd(run) < MAX - 8 then return true end
    local far, most
    for _, g in run.camps do
        if g ~= c and not g.boss and g.state == HERE then
            local _, e = nearest(run, g, false)
            for _, f in g.foes do if g.awake and not f.dead then local _, q = nearest(run, f.pos) e = math.min(e, q) end end
            if e > SPAWN * .8 and (not most or e > most) then far, most = g, e end
        end
    end
    if far then put_away(run, far) end
    return false
end
local function look_camp(run, k, c)
    local near, d = nearest(run, c, false)
    if c.state == ASLEEP then
        if c.god then if run.t0 + 1.5 < game.time() then call_god(run) end return end
        if d < SPAWN and (c.boss or room(run, c)) then
            if c.boss then -- a beaten boss stays beaten for those who beat it; it stands again for whoever has not
                local wanted = false
                for p in run.men do if not has(p, c.boss) and U.dist(pos_of(p) or run.d, c) < SPAWN + 12 then wanted = true end end
                if not wanted then return end
                c.taken = false
                chest_look(run, c)
            end
            camp_in(run, k, c)
        end
        return
    elseif c.state == CLEARED then
        -- The land fills again behind those who stay long.
        if not c.god and not c.ready and d > FAR and game.time() - c.cleared_at > AGAIN then c.taken = false put_away(run, c) chest_look(run, c) end
        return
    end
    local what = look_group(run, c, near, d)
    if what == "won" then
        c.won = true
        if c.boss then run.fallen[c.boss] = true end
        cleared(run, c)
    elseif c.state == HERE and not c.awake and (what == "hit" or near and d < WAKE and nearest(run, c, true) == near) then
        wake(run, c, near)
        all(run, (c.boss and unit_name(run.r, c.boss) or c.god and DB.ref(run.r.god).display_name or camp_name(run.r, c.purpose)) .. (c.god and "" or " wakes"))
        if Snd and Snd.cue then Snd.cue("camp_wake", c) end
        if (c.boss or c.god) and Snd and Snd.music then
            local music = c.boss and (run.r.boss_music and run.r.boss_music[c.boss] or Snd.boss_track(run.r.unit_prefix .. c.boss))
            for p in run.men do if music and U.dist(pos_of(p) or run.d, c) < SPAWN then Snd.music(p, music) end end
        end
    end
    if c.boss and Cam then for p in run.men do if U.dist(pos_of(p) or run.d, c) < 24 then Cam.wide(p, c.awake and what ~= "won" and up(p) and WIDE or 0) elseif c.awake then Cam.wide(p, 0) end end end
    if c.awake and (c.boss or c.god) and Hud then for p in run.men do Hud.boss(p, U.dist(pos_of(p) or run.d, c) < 24 and c.foes[1] or nil) end end
    if not c.boss and not c.god then folk(run, c, near, d) end
end
local function look_patrol(run, g)
    local near, d = nearest(run, g.at, true)
    if g.state == ASLEEP then
        if d < SPAWN and d > 14 and crowd(run) < MAX - 3 then
            local list = {}
            g.awake = false
            for i, rank in g == run.patrols[1] and {"grunt", "grunt", "champion"} or g == run.patrols[3] and {"grunt", "grunt", "champion"} or {"grunt", "grunt"} do
                local x, z = g.at.x + (i - 2) * 1.6, g.at.z + i % 2
                table.insert(list, {race = run.d.race, unit = rank, level = level_at(run, rank, g.at), pos = {x = x, y = ground(x, z, g.at.y) + .02, z = z}, variant = i, archer = i == 2})
            end
            g.state, g.foes = SPAWNING, {}
            queue(run, g, list)
        end
        return
    elseif g.state == CLEARED then
        if d > FAR and game.time() - g.cleared_at > AGAIN then g.state = ASLEEP end
        return
    end
    local what = look_group(run, g, near, d)
    if what == "won" then
        g.state, g.cleared_at = CLEARED, game.time()
        run.broken += 1
        all(run, "The patrol is broken.", "good")
    elseif g.state == HERE and not g.awake and near and (d < SIGHT or what == "hit") then
        wake(run, g, near)
        all(run, "A patrol spots you!", "bad")
        if Snd and Snd.cue then Snd.cue("patrol_horn", g.at) end
    end
end
-- A patrol that hunts nobody walks its branch there and back, as fast as its men follow.
local function walk_patrol(run, g)
    if g.state ~= HERE or g.awake then return end
    local to = g.way[g.leg]
    local x, z = to.x - g.at.x, to.z - g.at.z
    local d, step = math.sqrt(x * x + z * z), run.zone.patrol_speed * 60 / 40 * .6 / 6
    if d <= step then g.leg = g.leg % #g.way + 1 else g.at.x += x / d * step g.at.z += z / d * step g.at.y = to.y end
    local side = {x = -z / math.max(d, .1), z = x / math.max(d, .1)}
    for i, f in g.foes do
        if not f.dead and not f.gone then
            local off = (i - 2) * 1.5
            local hx, hz = g.at.x + side.x * off - f.pos.x, g.at.z + side.z * off - f.pos.z
            local h = math.sqrt(hx * hx + hz * hz)
            F.walk(f, h > .3 and hx / h or 0, h > .3 and hz / h or 0, h > .3 and math.min(1, .35 + h * .25) or 0)
        end
    end
end
local function look_ambush(run)
    local a = run.ambush
    if a.state == ASLEEP then
        if game.time() < a.due or not a.fighter then return end
        local prey
        for p in run.men do
            if up(p) then if U.dist(pos_of(p) or run.d.outpost, run.d.outpost) < run.d.outpost.r + 4 then return end prey = prey or p end
        end
        if not prey then return end
        local at = spot(run, pos_of(prey), 14, 17.5, 30)
        a.state, a.foes, a.awake = SPAWNING, {}, true
        queue(run, a, {{race = run.d.race, fighter = a.fighter, level = level_at(run, "fighter", at), pos = at, dormant = false}})
        all(run, (DB.get(a.fighter).display_name or "An ambusher") .. " ambushes you!", "bad")
        if Snd and Snd.cue then Snd.cue("patrol_horn", at) end
        return
    end
    if a.state == CLEARED then return end
    local near, d = nearest(run, a.foes[1] and a.foes[1].pos or run.d, true)
    local what = look_group(run, a, near, d)
    if what == "won" then a.state = CLEARED all(run, "The ambusher is down.", "good")
    elseif a.state == ASLEEP then a.due = game.time() + U.s(run.zone.ambush_after_ticks) end
end

-- ---- what one can do where one stands: the nearest of them, with the words for it
local function flame_ready(run, p, c) return has(p, c.boss) and not (c.state == HERE and c.awake) end
local function use_of(run, p, at)
    for k, c in run.camps do
        if U.dist(at, c.chest) < USE then
            if c.ready then return "Open the chest", function() open_chest(run, p, k, c) end end
            if not c.taken and not c.god then return c.boss and "The chest opens when its keeper falls" or "The chest opens when the camp is cleared" end
        end
    end
    if run.arena then
        if run.failed then return "Try the god again", function() if run.failed then call_god(run) end end end
        if U.dist(at, run.gate) < USE then return "Leave through the gate", function() Go.to(p, "lands", {land = run.land, alone = Party.of(p).leader ~= p}) end end
        return nil
    end
    local d, r = run.d, run.r
    if U.dist(at, d.gate) < 3 then return "Return to the castle", function() Go.home(p, "gate") end end
    if U.dist(at, d.quartermaster.use) < 2.6 then
        local cost, f = r.quartermaster_gold_per_level * run.level, man(p)
        local lacks = f and (f.hp < f.max_hp or f.mana < f.max_mana or next(f.cd or {}) ~= nil)
        if not lacks then return "The Quartermaster", function() say(p, "Quartermaster: \"You look fine to me.\"") end end
        return "Restock (" .. cost .. " gold)", function()
            if S and S.account and S.account(p).wallet.gold < cost then say(p, "Quartermaster: \"" .. cost .. " gold, friend. Come back with coins.\"", "bad") return end
            if S and S.gold then S.gold(p, -cost) end
            f.hp, f.mana, f.stamina = f.max_hp, f.max_mana, f.max_stamina
            table.clear(f.cd)
            say(p, "Quartermaster: \"Patched up. " .. cost .. " gold.\"", "good")
            if Snd and Snd.cue then Snd.cue("potion", p) end
        end
    end
    if U.dist(at, d.board) < 2.4 then return "Read the " .. board_name(run), function() board(p) end end
    if U.dist(at, d.god_gate) < 4 then
        if lit(p, r) >= 4 then
            return "Enter the " .. r.gate_name, function()
                if Party.of(p).leader ~= p then say(p, "Only the party's leader leads through the gate.") return end
                Go.to(p, "lands", {land = run.id, arena = true, region = short(r.arena)})
            end
        end
        return "Look at the " .. r.gate_name, function() say(p, "The " .. r.gate_name .. " is barred. Light all four braziers in the clearing to open it.") end
    end
    for i, b in d.braziers do
        local c = run.camps[#d.camps + i]
        local burns = has(p, c.boss)
        for _, from in {b, c.flame} do
            if U.dist(at, from) < (from == b and 2.6 or 3) and (from == b or burns) then
                if burns and flame_ready(run, p, c) then
                    return "Ride the flame", function()
                        local to = from == b and {x = c.flame.x, y = c.flame.y, z = c.flame.z + 2.4} or {x = b.x, y = b.y, z = b.z + 2.4}
                        local n = 0
                        for q in run.men do if up(q) and U.dist(pos_of(q), at) < 15 and (q == p or table.find(Party.of(p).members, q)) then n += 1 put(run, q, to, n) say(q, "The flame carries you.") end end
                        if Snd and Snd.cue then Snd.cue("portal", to) end
                    end
                end
                return "Look at the brazier", function() say(p, burns and unit_name(r, c.boss) .. "'s brazier burns." or "A cold brazier. It will burn when " .. unit_name(r, c.boss) .. " falls.") end
            end
        end
    end
    if U.dist(at, d.mast) < 3.5 then return "Climb the Beacon Mast", function() run.mast = true for q in run.men do out[q].all = true end all(run, "From the top of the Mast you can see every camp of the land.", "good") end end
    if U.dist(at, d.mouth) < 3.2 then
        return "Enter the " .. r.dungeon_name, function()
            if Party.of(p).leader ~= p then say(p, "Only the party's leader leads into the dungeon.") return end
            if not Go.to(p, "dungeon", {theme = r.theme}) then say(p, "The way down is shut.") end
        end
    end
    return nil
end

-- ---- the map
function Lands.map(p)
    local o = out[p]
    if not o then return nil end
    local run, d = o.run, o.run.d
    local at = pos_of(p) or run.spawn
    if run.arena then return {name = run.r.name, arena = true, x = run.c.x - 25, z = run.c.z - 25, w = 25, h = 25, cell = 2, marks = {{x = run.gate.x, z = run.gate.z, kind = "gate", label = "Way out"}}, me = {x = at.x, z = at.z}} end
    local function seen(x, z) return o.all or o.seen[math.floor((x - d.x + 100) / 10) * 32 + math.floor((z - d.z + 100) / 10)] == true end
    local marks = {{x = d.gate.x, z = d.gate.z, kind = "gate", label = "Castle gate"}, {x = d.quartermaster.x, z = d.quartermaster.z, kind = "shop", label = "Quartermaster"}, {x = d.board.x, z = d.board.z, kind = "board", label = board_name(run)}}
    local function add(q, kind, label, done, more)
        if not seen(q.x, q.z) then return end
        local m = more or {}
        m.x, m.z, m.kind, m.label, m.done = q.x, q.z, kind, label, done
        table.insert(marks, m)
    end
    add(d.god_gate, "god", run.r.gate_name, false, {open = lit(p, run.r) >= 4, unit = DB.ref(region(short(run.r.arena)).god).unit})
    add(d.spring, "spring", "Soak Spring")
    add(d.mast, "mast", "Beacon Mast", run.mast)
    add(d.mouth, "dungeon", run.r.dungeon_name)
    local bosses = {}
    for _, b in run.r.boss_camps do table.insert(bosses, unit_name(run.r, b)) end
    for k, c in run.camps do add(c, c.boss and "boss" or "camp", c.boss and unit_name(run.r, c.boss) or camp_name(run.r, c.purpose), c.boss and has(p, c.boss) or not c.boss and c.state == CLEARED, {n = c.index or k, unit = c.boss and run.r.unit_prefix .. c.boss, hard = c.hard, ready = c.ready, fighter = c.fighter ~= nil}) end
    for q in run.men do if q ~= p then local b = pos_of(q) if b then table.insert(marks, {x = b.x, z = b.z, kind = "friend", label = (game.entity(q) or {}).name}) end end end
    return {id = run.id, theme = run.r.theme, name = run.r.name, levels = {run.r.levels.x, run.r.levels.y}, lit = lit(p, run.r), bosses = bosses, x = d.x - 100, z = d.z - 100, w = 100, h = 100, cell = 2, rows = d.rows, seen = seen, colors = {["="] = COLORS[run.id][1], ["."] = COLORS[run.id][2], ["~"] = COLORS[run.id][3], [" "] = WILD}, marks = marks, me = {x = at.x, z = at.z}}
end
-- The small map: 14 by 9 cells of 6 m round the player.
local DOT = {camp = "#E0605C", boss = "#FF8A3A", god = "#E8B84A", spring = "#8FE0A0", mast = "#F6E3A8", dungeon = "#A890E0", gate = "#ECDFC4", friend = "#8FB8F0", shop = "#D99E2E", board = "#D99E2E"}
local function small_map(run, p, o, at)
    if not Hud or run.arena then return end
    local gx, gz = math.floor(at.x / 6), math.floor(at.z / 6)
    if o.hud.x == gx and o.hud.z == gz and tick - (o.hud.t or -99) < 90 then return end
    o.hud.x, o.hud.z, o.hud.t = gx, gz, tick
    local col, cells = COLORS[run.id], {}
    for j = 0, 8 do
        for i = 0, 13 do
            local c = letter(run, (gx + i - 6) * 6 + 3, (gz + j - 4) * 6 + 3)
            cells[j * 14 + i + 1] = c == "=" and col[1] or c == "." and col[2] or c == "~" and col[3] or WILD
        end
    end
    for _, m in Lands.map(p).marks do
        local i, j = math.floor(m.x / 6) - gx + 6, math.floor(m.z / 6) - gz + 4
        if i >= 0 and i < 14 and j >= 0 and j < 9 then cells[j * 14 + i + 1] = m.done and "#6C6470" or DOT[m.kind] or "#FFFFFF" end
    end
    cells[4 * 14 + 7] = "#FFFFFF"
    Hud.set(p, "map", {w = 14, h = 9, cells = cells, label = run.r.name})
end

-- ---- every player, three times a second
local function look_player(run, p, o)
    local at, f = pos_of(p), man(p)
    if not at then return end
    local free = open_at(run, at.x, at.z) or not run.arena and U.dist(at, run.gate) < 6
    for _, v in {{1.5, 0}, {-1.5, 0}, {0, 1.5}, {0, -1.5}} do free = free or open_at(run, at.x + v[1], at.z + v[2]) end -- the map's cells are coarse: its edge is walkable
    if free then
        if not f or not f.push_on then o.last = {x = at.x, y = at.y, z = at.z} end
        o.lost = 0
    else -- out in the wild (a blow, a leap): back to where the ground was still open
        o.lost = (o.lost or 0) + 1
        if o.lost >= 3 and o.last and U.dist(at, run.arena and run.c or run.d) < 400 then o.lost = 0 if f then F.warp(f, o.last) else game.move(p, o.last) end end
    end
    local text, fn = nil, nil
    if f == nil or not f.dead then text, fn = use_of(run, p, at) end
    o.use = fn
    if UI and o.text ~= text then o.text = text UI.interact(p, text and (fn and "X: " .. text or text) or nil) end
    if run.arena then return end
    o.seen[math.floor((at.x - run.d.x + 100) / 10) * 32 + math.floor((at.z - run.d.z + 100) / 10)] = true
    for dx = -13, 13, 6.5 do for dz = -13, 6.5, 6.5 do o.seen[math.floor((at.x + dx - run.d.x + 100) / 10) * 32 + math.floor((at.z + dz - run.d.z + 100) / 10)] = true end end -- what the camera shows
    small_map(run, p, o, at)
    if f and not f.dead and f.hp < f.max_hp and U.dist(at, run.d.spring) < 4 then F.heal(f, f.max_hp * run.r.spring_heal_percent / 100 / 3, f) end
    if tick % 60 < 10 then
        local side = {"Braziers lit: " .. lit(p, run.r) .. " of 4"}
        for i, j in run.jobs do if not o.claimed[i] then table.insert(side, {j.text .. (job_done(run, p, j) and ": claim at the board" or ""), job_done(run, p, j) and "#8FE0A0" or "#ECDFC4"}) end end
        if Hud then Hud.set(p, "side", side) end
    end
end
-- The gate, the braziers and the yards' flames show what somebody here has won.
local function look_flames(run)
    local d, gate = run.d, false
    for p in run.men do gate = gate or lit(p, run.r) >= 4 end
    swap(run, run, "portal", gate and "ld_portal_" .. d.race or "ld_bars", {x = d.god_gate.x, y = d.god_gate.y + .1, z = d.god_gate.z - .7})
    for i, b in d.braziers do
        local c, burns = run.camps[#d.camps + i], false
        for p in run.men do burns = burns or has(p, c.boss) end
        swap(run, c, "bowl", burns and "ld_flame_" .. i or nil, {x = b.x, y = b.y + .95, z = b.z})
        swap(run, c, "fire", burns and "ld_flame_" .. i or nil, c.flame)
    end
end
local function air(run, p)
    local at = pos_of(p)
    if at and game.effect then pcall(game.effect, MOTES[run.land], {x = at.x + math.random(-9, 9), y = at.y + 1.5, z = at.z + math.random(-9, 4)}) end
end

function Lands.start()
    F, Foes, AI, Boss, S, Loot, Q, UI, Hud, Snd, Fx, Look, Player, Go, Cam = opt("fight"), opt("foes"), opt("ai"), opt("boss"), opt("sheet"), opt("loot"), opt("quests"), opt("ui"), opt("hud"), opt("sound"), opt("fx"), opt("look"), opt("player"), require("go"), opt("camera")
    Go.register("lands", Lands)
    if Player and Player.on_fall then Player.on_fall(fell) end
end
function Lands.tick()
    tick += 1
    if not (F and Foes) then return end
    for _, run in runs do
        if run.queue[1] then spawn(run, table.remove(run.queue, 1)) end
        local t = tick % 10
        if t == 0 then
            for k, c in run.camps do look_camp(run, k, c) end
            if run.arena then wiped(run) end
        elseif t == 3 then
            for p in run.men do if game.entity(p) then look_player(run, p, out[p]) end end
        elseif t == 6 and not run.arena then
            for _, g in run.patrols do look_patrol(run, g) end
            look_ambush(run)
        elseif t == 8 and not run.arena then look_flames(run) end
        if not run.arena and t % 5 == 1 then for _, g in run.patrols do walk_patrol(run, g) end end
        if tick % 24 == 5 then for p in run.men do air(run, p) end end
        if run.kids and tick % 150 == 7 and nearest(run, run.d.outpost) then
            local o, a = run.d.outpost, math.random() * 6.283
            for i, id in run.kids do if id and game.entity(id) then pcall(game.walk_to, id, {x = o.x + math.cos(a + i * .3) * 5.5, y = o.y, z = o.z + 1 + math.sin(a + i * .3) * 5}, {later = true, run = true}) end end
        end
    end
end
function Lands.control(p, name, down)
    local o = out[p]
    if name ~= "use" or not down or not o or not o.use or UI and UI.is_open(p) then return end
    if (o.used or -9) > game.time() - .4 then return end
    o.used = game.time()
    local fn = o.use
    o.use, o.text = nil, false
    fn()
end
-- For tests: the run a player is in.
function Lands.run(p) return out[p] and out[p].run end
return Lands
