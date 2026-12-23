-- world: none
-- Survivor mode (survivor_run.gd, survivor_game.gd): twenty minutes on open ground in six acts. The horde comes in a ring round
-- the players, soul shards buy run levels, a run level deals three cards, each act ends with its boss. The kit fights by itself.
-- One field, so one run at a time: who comes while it runs joins it. The original's horde grows past what a voxel world can move,
-- so at most Survivor.CAP monsters live and each carries the Health, shards and XP of those left out ("weight").
local U = require("units")
local DB = require("db")
local K = require("training_kit")
local Auto = require("survivor_auto")
local Horde = require("survivor_horde")
local Cards, Go, Party
local Survivor = {CAP = 45, HALF = 58, CENTRE = {x = 400, y = 0, z = 0}, SEATS = 4, speed = 1, cost = 0}
local C = DB.get("survivors/survivor_config")
local PLACE = "survivor"
local PICK_SECONDS = 15
local MAX_SHARDS = 90
local EXTRA = 12
local run                               -- the run on the field
local F, Foes, S
local themes = {}
for i, id in C.acts do themes[i] = DB.get("dungeons/themes/" .. id) end
local LIGHT = {
    crypt = {sky_colour = "#6d7f78", horizon_colour = "#8d9a7c", fog_m = 260, ambient = .42, warmth = 0}, graveyard = {sky_colour = "#5d6f8c", horizon_colour = "#8796ad", fog_m = 170, ambient = .45, warmth = -.15},
    warcamp = {sky_colour = "#b98a62", horizon_colour = "#d8a878", fog_m = 260, ambient = .45, warmth = .2}, troll_caverns = {sky_colour = "#33504a", horizon_colour = "#4b7266", fog_m = 130, ambient = .4, warmth = -.1},
    ember_forge = {sky_colour = "#4a2622", horizon_colour = "#b2502c", fog_m = 150, ambient = .42, warmth = .3}, dragons_roost = {sky_colour = "#c9a86c", horizon_colour = "#f0d79a", fog_m = 300, ambient = .5, warmth = .15}}

local function size() local n = 0 for _, s in run.seats do if s.here then n += 1 end end return math.max(n, 1) end
local function standing(s) return s.here and s.f and not s.f.dead end
local function nearest_seat(pos)
    local best, bd
    for _, s in run.seats do
        if standing(s) then
            local x, z = s.f.pos.x - pos.x, s.f.pos.z - pos.z
            local d = x * x + z * z
            if not bd or d < bd then best, bd = s, d end
        end
    end
    return best, bd
end
local function everyone(fn) for _, s in run.seats do if s.here then fn(s.p, s) end end end
local function banner(text, kind) everyone(function(p) K.banner(p, text, kind, 3) end) end
local function act_length() return C.run_ticks / #C.acts end
local function monster_level(rank)
    local th = themes[run.act]
    return U.clamp(run.base + C.level_offset + run.t // C.level_every + (th.rank_level_offset[rank] or 0), 1, 30)
end
function Survivor.shards_for(level) return (C.shard_base + C.shard_step * level) * (100 + C.party_shard_percent * (size() - 1)) // 100 end

-- ---- monsters
local function inside(x, z)
    local c, h = Survivor.CENTRE, Survivor.HALF
    return {x = U.clamp(x, c.x - h, c.x + h), y = 0, z = U.clamp(z, c.z - h, c.z + h)}
end
local function around(pos, px, spread)
    -- Near the field's edge half of the ring lies outside: try again until the spot is far enough.
    local spot
    for _ = 1, 6 do
        local a, r = math.random() * 6.2832, (px + math.random() * spread) / 40
        spot = inside(pos.x + math.cos(a) * r, pos.z + math.sin(a) * r)
        if not K.near_flat(spot, pos, px / 40 * 0.8) then break end
    end
    return spot
end
local function ring_spot()
    local up = {}
    for _, s in run.seats do if standing(s) then table.insert(up, s) end end
    if #up == 0 then return inside(Survivor.CENTRE.x, Survivor.CENTRE.z) end
    return around(up[math.random(#up)].f.pos, C.ring_px, C.ring_spread_px)
end
-- How many monsters one of ours stands for.
local function weight()
    local want = (C.alive_start + (C.alive_end - C.alive_start) * math.min(run.t, C.run_ticks) / C.run_ticks) * (100 + C.party_alive_percent * (size() - 1)) / 100
    return math.floor(want), math.max(1, want / run.cap)
end
local function place_monster(rank, o)
    local _, w = weight()
    if rank == "boss" then w = 1 end
    local key = C.health_percent[rank] and rank or "grunt"
    o.level = math.max(1, o.level or monster_level(C.health_percent[rank] and rank or "grunt"))
    if rank == "fighter" then o.level = math.max(1, o.level + C.fighter_level_offset) end
    o.race, o.place, o.party, o.dungeon, o.variant = o.race or themes[run.act].race, PLACE, size(), true, math.random(0, 2)
    o.pos = o.pos or ring_spot()
    o.loot, o.drops = false, false
    o.health_percent, o.damage_percent = C.health_percent[key] * w, C.damage_percent[key] * (1 + (w - 1) / 2)
    local f
    if rank == "boss" then
        o.arena = {pos = Survivor.CENTRE, radius = Survivor.HALF}
        f = Foes.boss(o)
    else f = Foes.spawn(o) end
    if not f then return nil end
    f.survivor = {rank = rank, weight = w, level = o.level}
    run.top = math.max(run.top, o.level)
    run.monsters[f.id] = f
    if rank ~= "boss" and rank ~= "fighter" then Horde.take(f) end
    local near = nearest_seat(o.pos)
    if near and K.part("ai").provoke and f.brain then K.part("ai").provoke(f, near.f) end
    return f
end
local function adopt()                  -- the soldiers a boss calls come through Foes: they join the horde's count
    for _, f in F.all(PLACE) do
        if f.team ~= "kingdom" and not run.monsters[f.id] and not f.dead then
            f.survivor = {rank = "grunt", weight = 1, level = f.level, called = true}
            run.monsters[f.id] = f
        end
    end
end
local function alive()
    local n = 0
    for _, f in run.monsters do if not f.dead then n += 1 end end
    return n
end
local function drop_shard(pos, value)
    if #run.shards >= MAX_SHARDS then
        local last = run.shards[math.random(#run.shards)]
        last.v += value
        return
    end
    local id = game.spawn{kind = "shard", pos = {x = pos.x, y = 0.25, z = pos.z}, model = "md_shard", scale = value >= 8 and 1.5 or value >= 3 and 1.2 or 0.9, hover = true}
    table.insert(run.shards, {id = id, x = pos.x, z = pos.z, v = value})
end
local function fallen(f)
    local m = f.survivor
    if m.counted then return end
    m.counted, m.gone_at = true, run.t + C.corpse_ticks
    local rank = m.rank
    run.kills += math.max(1, math.floor(m.weight + math.random()))
    drop_shard(f.pos, math.max(1, math.floor((C.shards[rank] or 1) * m.weight + 0.5)))
    everyone(function(p, s)
        s.xp += K.kill_xp(rank, m.level, s.level, size(), C.kill_xp_bonus_percent) * m.weight * C.xp_percent / 100
        s.gold += (C.coins[rank] or 0) * C.coin_value_per_level * m.level / size()
        K.call("quests", "bump", p, "kill", 1, {race = f.race, rank = rank, mode = "survivor"})
    end)
    if rank == "boss" then
        run.bosses += 1
        table.insert(run.boss_kills, f.unit)
        everyone(function(p) K.call("hud", "boss", p, nil) K.call("quests", "bump", p, "boss", 1, f.unit) end)
        K.cue("jingle_round_win")
        if f == run.last_boss then Survivor.finish("won") end
    end
end

-- ---- acts
-- The ground of an act, stamped tile by tile from the players outward.
local function lay_ground(theme)
    local c, list = Survivor.CENTRE, {}
    local s = nearest_seat(c)
    local at = s and s.f.pos or c
    for i = 0, 7 do for k = 0, 7 do table.insert(list, {x = c.x - 56 + 16 * i, y = -0.25, z = c.z - 56 + 16 * k}) end end
    table.sort(list, function(a, b) return U.dist(a, at) < U.dist(b, at) end)
    run.ground = {name = "md_floor_" .. theme, list = list, n = 1}
end
local function set_act(n)
    run.act = n
    local th = themes[n]
    banner(string.format("Act %d: %s", n, th.name), "good")
    K.cue("jingle_fight")
    lay_ground(th.id)
    everyone(function(p)
        game.set_lighting(LIGHT[th.id], p)
        K.call("sound", "music", p, th.id)
        K.call("sound", "place", p, th.id)
    end)
end
-- An act's soldiers, duelists and boss: this act's at once, the next one's while this one is fought.
local function figures(n)
    if not themes[n] then return end
    local names = Foes.roster and Foes.roster(themes[n].race) or {}
    K.figures(themes[n].race, run.act_bosses[n], table.unpack(names))
end
local function act_boss(n)
    local th = themes[n]
    local last = n == #themes
    local kept = run.act
    run.act = n
    local f = place_monster("boss", {unit = run.act_bosses[n], race = th.race, level = monster_level("boss")})
    run.act = kept
    if not f then return end
    banner(last and "The last boss: " .. f.name or f.name .. " comes", "bad")
    K.cue("jingle_hard_wave")
    everyone(function(p) K.call("hud", "boss", p, f) end)
    if last then run.last_boss = f end
end
local function get_up()
    for _, s in run.seats do
        if s.here and s.f.dead then
            local mate = nearest_seat(s.f.pos)
            local at = mate and mate.f.pos or Survivor.CENTRE
            s.f = K.enter(s.p, PLACE, s.cards:build(), {x = at.x + 1.5, y = 0, z = at.z})
        end
    end
end
-- Packs come on top of the horde, up to a point: who does not kill meets no endless crowd.
local function pack(unit, n)
    n = math.min(n, run.cap + EXTRA - alive())
    for _ = 1, n do place_monster(unit, {unit = unit}) end
end
-- Runs what the clock brings between two ticks60 (from, to].
local function every(from, to, n) return to // n > from // n end
local function schedule(from, to)
    local len = act_length()
    if every(from, to, len) and from < C.run_ticks then
        local ended = to // len
        act_boss(ended)
        get_up()
        if ended < #themes then set_act(ended + 1) figures(ended + 2) end
    end
    if to >= C.packs_from and every(from, to, C.champion_every) then
        pack("champion", C.champion_pack + (run.act - 1) // C.pack_growth_acts)
    end
    if to >= C.packs_from and every(from, to, C.elite_every) then
        pack("elite", run.act - 1 >= C.second_elite_act and 2 or 1)
    end
    if every(from + len / 2, to + len / 2, len) and to < C.run_ticks then
        local names = Foes.roster and Foes.roster(themes[run.act].race) or {}
        if #names > 0 then
            local f = place_monster("fighter", {fighter = names[math.random(#names)]})
            if f then banner(f.name .. " wants a duel", "bad") end
        end
    end
end

-- ---- shards, levels, cards
local function gain(n)
    run.shard_count += n
    while run.shard_count >= Survivor.shards_for(run.level + 1) do
        run.shard_count -= Survivor.shards_for(run.level + 1)
        run.level += 1
        everyone(function(p, s) s.waiting += 1 K.cue("jingle_levelup", p) end)
    end
end
local function move_shards(dt)
    local fly = C.shard_speed_px / 40 * dt
    for i = #run.shards, 1, -1 do
        local q = run.shards[i]
        local s, dd = nearest_seat(q)
        if s then
            local r = s.f.radius or 24
            local pull, take = (C.pull_px + s.pull + r) / 40, (C.take_px + r) / 40
            if dd <= take * take then
                gain(q.v)
                game.remove(q.id)
                run.shards[i] = run.shards[#run.shards]
                table.remove(run.shards)
            elseif dd <= pull * pull then
                local d = math.sqrt(dd)
                local step = math.min(fly, d)
                q.x += (s.f.pos.x - q.x) / d * step
                q.z += (s.f.pos.z - q.z) / d * step
                game.move(q.id, {x = q.x, y = 0.4, z = q.z})
            end
        end
    end
end
local function show_hand(s)
    K.call("ui", "open", s.p, "cards", {title = "Run level " .. run.level - s.waiting + 1, cards = s.hand, pick = function(i) if game.time() - s.hand_at > .33 then Survivor.pick(s.p, i) end end})
end
local function deal(s)
    local share = s.f.hp / math.max(s.f.max_hp, 1) * 100
    s.hand = s.cards:draw(s.pull / C.magnet_step_px, share)
    s.hand_at, s.focus = game.time(), 1
    if #s.hand == 0 then s.hand = nil s.waiting = math.max(0, s.waiting - 1) return end
    show_hand(s)
end
local function seat_of(p) if run then for _, s in run.seats do if s.p == p and s.here then return s end end end return nil end
function Survivor.hand(p) local s = seat_of(p) return s and s.hand end
function Survivor.pick(p, i)
    local s = seat_of(p)
    local card = s and s.hand and s.hand[i]
    if not card then return false end
    s.hand = nil
    s.waiting = math.max(0, s.waiting - 1)
    if card.kind == "magnet" then s.pull += C.magnet_step_px
    elseif card.kind == "heal" then F.heal(s.f, s.f.max_hp * C.heal_percent / 100, s.f)
    elseif s.cards:apply(card) and not s.f.dead then
        F.refit(s.f, s.cards:build())
    end
    K.cue("ui_confirm", p)
    if s.waiting > 0 then deal(s) end
    if not s.hand then K.call("ui", "close", p) K.lock(p, false) end
    return true
end
local function held()
    local any = false
    for _, s in run.seats do
        if s.here then
            if not s.hand and s.waiting > 0 and not s.f.dead then deal(s) end
            if s.hand then
                -- Alone, the hand waits for ever; in company it picks its first card after a while.
                if not K.call("ui", "is_open", s.p) then show_hand(s) end
                if size() > 1 and game.time() - s.hand_at > PICK_SECONDS then Survivor.pick(s.p, 1) end
                any = any or s.hand ~= nil
            end
        end
    end
    return any
end
-- While somebody chooses, the field stands still.
local function freeze(on)
    if run.held == on then return end
    run.held = on
    for _, f in run.monsters do
        if not f.dead then
            f.dormant, f.locked = on and "held" or nil, on or nil
        end
    end
    everyone(function(p, s) s.f.no_harm = on or nil if not s.hand then K.lock(p, on) end end)
end

-- ---- the end
local function clock_text() return K.clock(run.t / 60) end
local function chest_ticks(perks) return C.chest_after_ticks - (perks.sooner or 0) * 60 end
local function pay(s, how)
    if s.paid then return end
    s.paid = true
    local p, lines, loot = s.p, {}, {}
    local perks = K.call("realm", "perks", p, "survivor") or {}
    local depth = U.clamp(C.chest_depth_base + run.bosses, 1, 4)
    local lasted = run.t >= chest_ticks(perks) or how == "won"
    local xp = s.xp
    if lasted then
        loot = K.call("loot", "chest", p, {source = "survivor", level = run.top, monster_level = run.top, depth = depth, boss = how == "won", boss_kills = run.boss_kills, perks = perks,
            bonus = {gear_rolls = C.chest_extra_gear_rolls, jewel_rolls = C.chest_extra_jewel_rolls, gold_percent = C.chest_gold_percent}}) or {}
        xp += K.chest_xp(run.top, run.top, s.level, C.kill_xp_bonus_percent) * C.xp_percent / 100
        K.call("realm", "cart", p, run.top, depth, "survivor")
        K.call("realm", "use_fed", p)
    end
    xp = math.floor(xp)
    local gold = math.floor(s.gold * (100 + (perks.coins or 0)) / 100)
    local before = K.level(p)
    if xp > 0 then K.call("sheet", "xp", p, xp) end
    if gold > 0 then K.call("sheet", "gold", p, gold) end
    K.call("quests", "bump", p, "survivors_runs", 1)
    K.call("quests", "bump", p, "survivors_best_seconds", run.t // 60)
    if how == "won" then K.call("quests", "bump", p, "survivors_won", 1) end
    table.insert(lines, string.format(how == "won" and "You survived all %d acts." or how == "fell" and "You fell in act %d." or "You left the field in act %d.", how == "won" and #themes or run.act))
    local numbers = {{"Time", clock_text()}, {"Kills", run.kills}, {"Bosses", run.bosses}, {"Run level", run.level}, {"Experience", "+" .. xp}, {"Gold", "+" .. gold}}
    if K.level(p) > before then table.insert(lines, "Level up! Visit the Trainer.") end
    if not lasted then table.insert(lines, string.format("Survive %d minutes to bring loot home.", chest_ticks(perks) // 3600)) end
    return lines, loot, numbers
end
function Survivor.finish(how)
    if not run or run.over then return end
    freeze(false)
    run.over = how
    run.over_at = game.time()
    local title = how == "won" and "You survived" or "You fell"
    banner(how == "won" and "Victory" or "You fell", how == "won" and "good" or "bad")
    everyone(function(p, s)
        K.cue(how == "won" and "jingle_victory" or "jingle_defeat", p)
        local lines, loot, numbers = pay(s, how)
        game.after(2, function()
            if not s.here then return end
            K.result(p, {title = title, won = how == "won", lines = lines, loot = loot, numbers = numbers, buttons = {{id = "again", text = "Play again"}, {id = "leave", text = "Leave"}}}, function(id)
                if id == "again" and Party.of(p).leader == p then Go.to(p, "survivor", {}) else Go.home(p, "survivor") end
            end)
        end)
    end)
end
local function clear()
    if not run then return end
    for _, f in run.monsters do if F.of(f.id) == f then K.remove(f) end end
    if Foes.clear then Foes.clear(PLACE) end
    for _, q in run.shards do game.remove(q.id) end
    Horde.clear()
    run = nil
end

-- ---- coming and going
local function sit(p, n)
    local class = (K.call("sheet", "char", p) or {}).class
    local s = {p = p, here = true, waiting = 0, pull = 0, xp = 0, gold = 0, level = K.level(p)}
    local book = K.part("skillbook")
    s.cards = Cards.new(K.mine(p), class, book.picks and function(a) return book.picks(p, a.id) end)
    local mate = #run.seats > 0 and nearest_seat(Survivor.CENTRE)
    local at = mate and mate.f.pos or Survivor.CENTRE
    s.f = K.enter(p, PLACE, s.cards:build(), {x = at.x + (n - 1) * 1.6, y = 0, z = at.z}, math.pi / 2)
    -- The run's own auto combat fires Combo, Unique and Specials; of the player's options only the Super's counts.
    local flags = (s.f.sheet and s.f.sheet.auto or 0) // 8 % 2 * 8
    K.call("player", "auto", p, flags)
    table.insert(run.seats, s)
    game.set_lighting(LIGHT[themes[run.act].id], p)
    K.call("sound", "music", p, themes[run.act].id)
    K.hud(p, "mode_hint", "You move, dodge and defend; the Super is yours to fire. Everything else fights by itself.")
    game.after(12, function() if s.here then K.hud(p, "mode_hint", nil) end end)
    return s
end
function Survivor.enter(party, opts)
    F, Foes, S = K.part("fight"), K.part("foes"), K.part("sheet")
    Cards = require("survivor_cards")
    if run and (run.over or size() == 0) then clear() end
    if run then
        local here = 0
        for _, s in run.seats do if s.here then here += 1 end end
        if here == 0 then clear() end
    end
    local fresh = not run
    if fresh then
        run = {t = 0, act = 1, seats = {}, monsters = {}, shards = {}, shard_count = 0, level = 0, kills = 0, bosses = 0, boss_kills = {}, act_bosses = {}, top = 1, base = 1, cap = Survivor.CAP, held = false, hud = 0}
        for i, th in themes do run.act_bosses[i] = th.bosses[math.random(#th.bosses)] end
        local total = 0
        for _, p in party.members do total += K.level(p) end
        run.base = total // math.max(#party.members, 1)
        if opts.at then run.t = math.floor(opts.at * 60) run.act = U.clamp(run.t // act_length() + 1, 1, #themes) end
    end
    for _, p in party.members do
        local taken = 0
        for _, s in run.seats do if s.here then taken += 1 end end
        if taken >= Survivor.SEATS then
            K.say(p, "The field is full: four fight there already.", "bad")
            game.after(0.5, function() Go.home(p, "full") end)
        else sit(p, taken + 1) end
    end
    if fresh then
        K.field(PLACE, Survivor.CENTRE, {x = Survivor.HALF + 1.5, z = Survivor.HALF + 1.5})
        set_act(run.act)
        figures(run.act)
        figures(run.act + 1)
    end
end
-- May a friend of q still come in?
function Survivor.open(q)
    if not run or run.over or not seat_of(q) then return "The run is over." end
    local n = 0
    for _, s in run.seats do if s.here then n += 1 end end
    return n < Survivor.SEATS and "" or "The field is full: four fight there already."
end
function Survivor.leave(p, why)
    local s = seat_of(p)
    if s then
        if s.hand then s.hand = nil K.call("ui", "close", p) end
        if not run.over and why ~= "gone" then
            local lines, _, numbers = pay(s, "left")
            if lines then
                for _, l in lines do K.say(p, l) end
                K.say(p, string.format("Experience %s   Gold %s", numbers[5][2], numbers[6][2]))
            end
        end
        s.here = false
        local left = 0
        for _, o in run.seats do if o.here then left += 1 end end
        if left == 0 then clear() end
    end
    K.exit(p)
end

-- ---- each tick
local function show()
    local text = string.format("Act %d  %s", run.act, themes[run.act].name)
    local need = Survivor.shards_for(run.level + 1)
    everyone(function(p, s)
        K.hud(p, "mode_title", text)
        K.hud(p, "mode_clock", clock_text())
        K.hud(p, "mode_right", string.format("Kills %d   Gold %d", run.kills, s.gold))
        K.hud(p, "mode_bar", run.shard_count / need)
        K.hud(p, "mode_bar_text", "Run level " .. run.level)
    end)
end
function Survivor.tick(dt)
    if not run then return end
    if run.ground then
        for _ = 1, 4 do
            local at = run.ground.list[run.ground.n]
            if not at then run.ground = nil break end
            pcall(game.stamp, run.ground.name, at, 90 * math.random(0, 3))
            run.ground.n += 1
        end
    end
    run.hud += 1
    if run.hud % 6 == 0 then show() end
    if run.over then return end
    freeze(held())
    if run.held then return end
    local began = game.clock()
    local from = run.t
    run.t += math.max(1, math.floor(dt * 60 * Survivor.speed + 0.5))
    local down = true
    for _, s in run.seats do if standing(s) then down = false end end
    if down then Survivor.finish("fell") return end
    schedule(from, run.t)
    if run.over then return end
    if run.hud % 15 == 0 then adopt() end
    for id, f in run.monsters do
        if f.dead then
            fallen(f)
            if run.over then return end
            if run.t >= f.survivor.gone_at and f ~= run.last_boss then
                run.monsters[id] = nil
                if F.of(id) == f then K.remove(f) end
            end
        elseif f.gone or F.of(id) ~= f then run.monsters[id] = nil end
    end
    local want = math.min(weight(), run.cap)
    if alive() < want then place_monster("grunt", {unit = "grunt"}) end
    if run.hud % 15 == 0 then
        local far = C.recycle_px / 40
        for id, f in run.monsters do
            if not f.dead and f.survivor.rank ~= "boss" and f.survivor.rank ~= "fighter" then
                local _, dd = nearest_seat(f.pos)
                if dd and dd > far * far then
                    local at = ring_spot()
                    F.warp(f, at)
                end
            end
        end
    end
    move_shards(dt)
    Horde.tick(run)
    for _, s in run.seats do if standing(s) then Auto.play(s.f, F) end end
    Survivor.cost = Survivor.cost * 0.95 + (game.clock() - began) * 0.05
    -- A slow computer gets fewer, heavier monsters.
    if run.hud % 60 == 0 then
        local used = F.cost + (K.part("ai").cost or 0) + Horde.cost + Survivor.cost
        if used > 22 then run.cap = math.max(26, run.cap - 3) elseif used < 14 and run.cap < Survivor.CAP then run.cap += 1 end
    end
end
-- One's own auto combat is on in the run, whatever the Combat options say; Super, Dodge and Block stay in the player's hands.
function Survivor.start()
    K.falls()
    Go, Party = require("go"), require("party")
    Go.register("survivor", Survivor)
    F = K.part("fight")
    if F.on then
        F.on("before_hit", function(h) if run and run.held and h.target and h.target.place == PLACE then h.cancel = true end end)
    end
end
function Survivor.control(p, name, down)
    local s = seat_of(p)
    if not s or not s.hand or not down or game.time() - s.hand_at < 0.33 then return end
    if name == "special1" or name == "special2" or name == "special3" then Survivor.pick(p, tonumber(string.sub(name, 8)))
    elseif name == "use" then Survivor.pick(p, s.focus) end
end
-- What pages and tests read.
function Survivor.state() return run end
return Survivor
