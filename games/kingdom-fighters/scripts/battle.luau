-- world: none
-- Battles (battle_runner.gd, battle_config.gd): the siege on three lanes. mode "defend": the castle's own gate against a race that
-- comes in waves and ends on a warlord; "attack": the army marches on a territory's gate; "outpost": a raid on a land the Kingdom holds.
-- The gate is a fighter that is made whole every tick: what it lost comes off the gate's strength.
-- Go.to(p, "battle", {threat = 1..5}) or {territory = id, mode = "attack"} or {mode = "outpost"} (the raid that has landed).
-- One siege field, so one siege at a time; who comes while it is fought leads a lane in it. At most Battle.FIELD soldiers a side stand
-- on the field at once: the rest step in from the gate or the camp as others fall, so every soldier is still fought and counted.
local U = require("units")
local DB = require("db")
local K = require("training_kit")
local C = DB.get("battles/battle_config")
local Battle = {FIELD = 16, speed = 1, cost = 0, DEFEND = "defend", ATTACK = "attack", OUTPOST = "outpost"}
local PLACE = "battle"
local CENTRE = {x = -500, z = 0}
local FORT = {x = -500, y = 0, z = -31.5}
local RACES = {"goblin", "skeleton", "orc", "troll", "demon", "dragonkin"}
local KINDS = {"elite", "champion", "archer", "grunt"}
local QUIET, SOON = 600, 180            -- ticks60 of an empty field after which the next wave sets out, and how soon it is there
local LEVELS_WALLS = 8                  -- percent the gate gains a level of the defender's Walls (castle_config: gate_percent_per_level)
Battle.ORDERS = {"Push", "Hold", "Fall back to me"}
local Go, F, Foes, AI, R
local war
local floor, clamp = math.floor, U.clamp

local function at(list, threat) return list[clamp(threat, 1, #list)] end
local function spot(x, y) return {x = CENTRE.x + x / 40, y = 0, z = CENTRE.z + y / 40} end
local function lane_x(lane) return (2 * lane - (C.lanes - 1)) * C.lane_spacing_px / 2 end
local function lanes() return {1, 0, 2} end                 -- the leader's lane first
local function file(n) return (2 * (n % 4) - 3) * C.rank_spacing_px / 2 end
local function hold_spot(lane, n) return spot(lane_x(lane) + file(n), C.gate_y_px + C.hold_line_px + n // 4 * C.rank_spacing_px) end
local function push_spot(lane, n) return spot(lane_x(lane) + file(n), C.spawn_y_px - C.push_stop_px + n // 4 * C.rank_spacing_px) end
local function attack_spot(lane, n) return spot(lane_x(lane) + file(n), C.spawn_y_px - C.attack_start_px + n // 4 * C.rank_spacing_px) end
local function attack_push(lane, n) return spot(lane_x(lane) * .35 + file(n), C.gate_y_px + C.gate_front_px + n // 4 * C.rank_spacing_px) end
local function gate_front(lane) return spot((2 * lane - (C.lanes - 1)) * C.gate_goal_spread_px / 2, C.gate_y_px + C.gate_front_px) end
local function everyone(fn) for _, l in war.leaders do if l.here then fn(l.p, l) end end end
local function banner(text, kind) everyone(function(p) K.banner(p, text, kind, 3) end) end
local function standing(l) return l.here and l.f and not l.f.dead end
local function size() local n = 0 for _, l in war.leaders do if l.here then n += 1 end end return math.max(n, 1) end

-- ---- numbers the pages show too
function Battle.waves(threat) return at(C.waves_per_threat, threat) end
function Battle.enemy_level(level, threat) return clamp(level + threat, 1, C.enemy_level_cap) end
function Battle.garrison(threat)
    return {grunt = at(C.garrison_grunts, threat), archer = at(C.garrison_archers, threat), champion = at(C.garrison_champions, threat), elite = at(C.garrison_elites, threat)}
end
local function count(mix) local n = 0 for _, k in KINDS do n += math.max(mix[k] or 0, 0) end return n end
-- Another number of soldiers with the same shares.
local function scaled(mix, want)
    local total, out, given = count(mix), {}, 0
    if want <= 0 or total == 0 then return mix end
    for _, k in {"elite", "champion", "archer"} do out[k] = floor((mix[k] or 0) * want / total + 0.5) given += out[k] end
    out.grunt = math.max(0, want - given)
    return out
end
-- The army dealt into battalions: the first is filled before the next gets a soldier, every kind dealt round in turn.
function Battle.battalions(army)
    local total = math.min(count(army), C.battalion_size * C.max_battalions)
    local n = math.min(math.ceil(total / C.battalion_size), C.max_battalions)
    local out, room, i = {}, {}, 0
    for b = 1, n do out[b], room[b] = {}, math.min(C.battalion_size, total - (b - 1) * C.battalion_size) end
    if n == 0 then return out end
    for _, kind in KINDS do
        for _ = 1, math.max(army[kind] or 0, 0) do
            local tries = 0
            while tries < n and #out[i % n + 1] >= room[i % n + 1] do i += 1 tries += 1 end
            if tries >= n then return out end
            table.insert(out[i % n + 1], kind)
            i += 1
        end
    end
    return out
end

-- ---- soldiers
local armor_of = {}
local function armor_for(unit)
    if armor_of[unit] then return armor_of[unit] end
    local out = {}
    for _, a in DB.refs(C.soldier_armor) do if a.soldier_unit == unit then out[K.SLOTS[a.slot + 1]] = a end end
    armor_of[unit] = out
    return out
end
local function goal(f, pos, leash, radius)
    if AI.goal then AI.goal(f, pos, radius or C.goal_radius_px, leash) end
end
local function ally(kind, n, pos, lane)
    local unit = kind == "archer" and "grunt" or kind
    local f = Foes.spawn{race = "human", unit = unit, level = war.soldier_level, pos = pos, place = PLACE, team = "kingdom", archer = kind == "archer", variant = n, loot = false, drops = false,
        yaw = -math.pi / 2, kind = "soldier",
        health_percent = C.ally_health_percent, damage_percent = C.ally_damage_percent * (kind == "archer" and war.archer_percent or 100) / 100}
    if not f then return nil end
    -- The Kingdom's own arms in place of the race's.
    local spec = f.spec
    spec.weapon, spec.armor = DB.ref(C["weapon_" .. kind]), armor_for(unit)
    F.refit(f, spec)
    K.call("look", "weapon", f.id, f.weapon)
    f.siege = {kind = kind, lane = lane, n = n, side = 1}
    war.soldiers[f.id] = f
    return f
end
local function enemy(rank, pos, lane)
    war.spawned += 1
    local f
    if rank == "warlord" then
        local names = Foes.roster(war.race)
        f = Foes.spawn{race = war.race, fighter = names[math.random(#names)], level = war.enemy_level, pos = pos, place = PLACE, party = size(), loot = false, drops = false, yaw = math.pi / 2}
    else
        f = Foes.spawn{race = war.race, unit = rank == "archer" and "grunt" or rank, archer = rank == "archer", level = war.enemy_level, pos = pos, place = PLACE, party = size(), dungeon = true,
            variant = war.spawned, loot = false, drops = false, yaw = math.pi / 2, health_percent = C.enemy_health_percent, damage_percent = C.enemy_damage_percent}
    end
    if not f then return nil end
    f.siege = {kind = rank, lane = lane, n = war.spawned, side = 2}
    war.foes[f.id] = f
    return f
end
-- Reserves: {kind, lane, n, side, garrison}; each steps in when its side has room.
local function reserve(list, kind, lane, n, more)
    local r = {kind = kind, lane = lane, n = n}
    for k, v in more or {} do r[k] = v end
    table.insert(list, r)
end
local function alive(list) local n = 0 for _, f in list do if not f.dead then n += 1 end end return n end
-- The first line-up takes its places three at a time (a soldier costs a few ms to make); later ones come from the rear.
local function step_in()
    local begin = not war.begun
    local room = Battle.FIELD - alive(war.soldiers)
    local waits = room > 0 and war.reserve[1] ~= nil
    room = begin and math.min(room, 3) or room
    while room > 0 and war.reserve[1] and (begin or war.t >= war.next_ally) do
        local r = table.remove(war.reserve, 1)
        local pos = begin and (war.mode == "attack" and attack_spot(r.lane, r.n) or hold_spot(r.lane, r.n)) or war.mode == "attack" and spot(lane_x(r.lane), C.spawn_y_px) or gate_front(r.lane)
        local f = ally(r.kind, r.n, pos, r.lane)
        if f then f.siege.garrison = r.garrison end
        war.next_ally = war.t + 40
        room -= 1
    end
    if war.mode == "attack" then
        room = Battle.FIELD - alive(war.foes)
        waits = waits or room > 0 and war.defence[1] ~= nil
        room = begin and math.min(room, 3) or room
        while room > 0 and war.defence[1] and (begin or war.t >= war.next_foe) do
            local r = table.remove(war.defence, 1)
            local f = enemy(r.kind, begin and hold_spot(r.lane, r.n) or gate_front(r.lane), r.lane)
            if f then goal(f, hold_spot(r.lane, r.n), C.hold_leash_px) end
            war.next_foe = war.t + 40
            room -= 1
        end
    end
    war.begun = not waits or war.begun
end
local function wall_archers(n, side)
    n = math.min(n, C.max_wall_archers)
    for i = 0, n - 1 do
        local x = n == 1 and 0 or (2 * i - (n - 1)) * C.wall_archer_spread_px / (2 * (n - 1))
        local pos = spot(x, C.gate_y_px + C.wall_archer_back_px)
        local f
        if side == 1 then
            f = ally("archer", i, pos, 1)
            if f then war.soldiers[f.id] = nil end
        else
            f = enemy("archer", pos, 1)
        end
        if f then
            f.siege.wall = true
            table.insert(war.others, f)
            goal(f, pos, C.wall_archer_leash_px)
        end
    end
end
-- Sworn fighters and a governor lead the lanes no player leads.
local function sworn(list)
    local free = {}
    for _, l in lanes() do
        local led = false
        for _, s in war.leaders do led = led or s.here and s.lane == l end
        if not led then table.insert(free, l) end
    end
    local sheet = K.part("sheet")
    for i, who in list do
        if not free[i] then break end
        local lane = free[i]
        local spec = sheet.spec_of and who.char and sheet.spec_of(who.char)
        if spec then
            spec.owner, spec.team, spec.place, spec.name = nil, "kingdom", PLACE, who.name
            local pos = war.mode == "attack" and attack_spot(lane, 0) or hold_spot(lane, 0)
            pos.z += (war.mode == "attack" and 1 or -C.sworn_lane_back_ranks) * C.rank_spacing_px / 40
            local f = K.spawn(spec, pos, -math.pi / 2, {ai = "ai/versus", class = who.class, char = who.char})
            f.siege = {kind = "sworn", lane = lane, n = 0, side = 1}
            table.insert(war.others, f)
            goal(f, pos, C.hold_leash_px)
        end
    end
end

-- ---- the field
local GATE_STAGE = {{.66, "md_gate_0"}, {.33, "md_gate_1"}, {0, "md_gate_2"}, {-1, "md_gate_3"}}
local function gate_look()
    local share = war.gate / war.gate_max
    for _, s in GATE_STAGE do
        if share > s[1] or s[1] < 0 then
            if war.gate_model ~= s[2] then
                if war.gate_model then K.cue("hit_heavy") end
                war.gate_model = s[2]
                if war.gate_prop then game.remove(war.gate_prop) end
                war.gate_prop = game.spawn{kind = "gate_leaf", pos = {x = FORT.x, y = 0, z = -34 + .6}, model = s[2]}
            end
            return
        end
    end
end
local function make_gate(percent)
    war.gate_max = floor((C.gate_base + C.gate_per_level * war.enemy_level) * at(C.gate_percent, war.threat) / 100 * math.max(percent, 1) / 100)
    war.gate = war.gate_max
    local pos = spot(0, C.gate_y_px)
    local id = game.spawn{kind = "gate", name = "", pos = pos}
    local g = F.add(id, {team = war.mode == "attack" and "wild" or "kingdom", place = PLACE, name = "Gate", level = 1, rank = 0, hp = 1000000, mana = 0, stamina = 100, speed = 0, radius = 80, stats = {},
        armor = {}, weapon = DB.get("weapons/fists/fists")})
    g.still, g.is_gate = true, true
    war.gate_f, war.gate_pos = g, pos
    gate_look()
end
local function keep_gate(ticks)
    local g = war.gate_f
    local lost = math.max(0, g.max_hp - g.hp)
    if lost > 0 then
        war.gate -= lost
        war.gate_hit = war.t
        if (war.shake or -999) < war.t - 90 then war.shake = war.t K.cue("impact_heavy", war.gate_pos) end
    end
    if war.push and war.mode ~= "attack" then war.gate -= war.gate_max * C.final_push_permille_per_second / 1000 * ticks / 60 end
    F.renew(g)
    war.gate = math.max(0, war.gate)
    gate_look()
end
local function fort(who)
    if Battle.fort == who or not Battle.fort and who == "kingdom" then Battle.fort = who return end
    Battle.fort = who
    -- The other front has other shapes: what stood there goes first, a slice a tick.
    for i = 0, 8 do
        game.after(i / 30, function() pcall(game.box, {x = FORT.x - 20, y = i, z = -34}, {x = FORT.x + 19.75, y = i + .75, z = -29.25}, nil) end)
    end
    game.after(.4, function() pcall(game.stamp, "md_fort_" .. who, FORT, 0) end)
end

-- ---- waves
local function make_queue(soldiers)
    local q = {}
    local waves, last = at(C.waves_per_threat, war.threat), 0
    for w = 0, waves - 1 do
        local base, i = C.wave_first_tick + w * C.wave_interval_ticks, 0
        last = base
        local mix = {{"grunt", at(C.wave_grunts, war.threat)}, {"archer", at(C.wave_archers, war.threat)}, {"champion", at(C.wave_champions, war.threat)}, {"elite", w + 1 >= C.elite_from_wave and at(C.wave_elites, war.threat) or 0}}
        for _, m in mix do
            for _ = 1, m[2] do
                table.insert(q, {t = base + i * C.wave_trickle_ticks, rank = m[1], lane = (i + w) % C.lanes, dx = math.random(-C.spawn_spread_px // 2, C.spawn_spread_px // 2), wave = w + 1})
                i += 1
            end
        end
    end
    local t = last + C.warlord_delay_ticks
    local band = {}
    for _ = 1, at(C.warband_elites, war.threat) do table.insert(band, "elite") end
    for _ = 1, at(C.warband_champions, war.threat) do table.insert(band, "champion") end
    for k, rank in band do table.insert(q, {t = t, rank = rank, lane = 1, dx = (k - 1 - #band // 2) * C.rank_spacing_px, band = true}) end
    if soldiers and soldiers > 0 then
        -- The raid brings exactly as many: each is kept, dropped or doubled in turn, so every wave keeps its share.
        local out, total = {}, #q
        for i, e in q do
            for c = 0, i * soldiers // total - (i - 1) * soldiers // total - 1 do
                local x = table.clone(e)
                x.t, x.lane = e.t + c * C.wave_trickle_ticks, (e.lane + c) % C.lanes
                table.insert(out, x)
            end
        end
        q = out
    end
    table.insert(q, {t = t, rank = "warlord", lane = 1, dx = 0})
    for i, e in q do e.i = i end
    table.sort(q, function(a, b) return a.t < b.t or a.t == b.t and a.i < b.i end)
    war.queue, war.waves = q, waves
end
local function spawn_due()
    local n = alive(war.foes)
    -- Nobody waits a minute before an empty field: a beaten wave calls the next one.
    if n > 0 or war.wave == 0 or not war.queue[1] then war.quiet = war.t
    elseif war.t - war.quiet >= QUIET and war.queue[1].t - war.t > SOON then
        local sooner = war.queue[1].t - war.t - SOON
        for _, e in war.queue do e.t -= sooner end
        war.quiet = war.t
    end
    while war.queue[1] and (war.queue[1].t <= war.t or war.push) and n < Battle.FIELD + (war.queue[1].rank == "warlord" and 4 or 0) do
        local e = table.remove(war.queue, 1)
        n += 1
        local f = enemy(e.rank, spot(lane_x(e.lane) + e.dx, C.spawn_y_px + war.spawned % 3 * 40), e.lane)
        if f then goal(f, gate_front(e.lane), nil) end
        if e.rank == "warlord" and f then
            war.warlord = f
            banner(f.name .. ", the warlord, is here", "bad")
            K.cue("jingle_hard_wave")
            everyone(function(p) K.call("hud", "boss", p, f) end)
        elseif e.wave and e.wave ~= war.wave then
            war.wave = e.wave
            banner(string.format("Wave %d of %d", e.wave, war.waves), "bad")
            K.cue("jingle_hard_wave")
        end
    end
end

-- ---- orders
local function rescuers()
    local down
    for _, l in war.leaders do if l.here and l.f and l.f.dead then down = down or l end end
    if not down then war.rescue = nil return end
    local near = {}
    for _, f in war.soldiers do if not f.dead and f.siege.kind ~= "archer" then table.insert(near, {U.dist(f.pos, down.f.pos), f}) end end
    table.sort(near, function(a, b) return a[1] < b[1] end)
    war.rescue = {leader = down}
    down.f.tomb = down.f.tomb or DB.get("sim_config").tombstone_hits
    for i = 1, math.min(C.rescuers, #near) do
        local f = near[i][2]
        war.rescue[f] = true
        goal(f, down.f.pos, 40, 24)
        -- They break the stone with their own blows, one a second.
        if near[i][1] < 1.9 and war.t >= (f.siege.blow or 0) and down.f.tomb then
            f.siege.blow = war.t + 60
            F.poke(down.f, f)
        end
    end
end
local function give_goals()
    rescuers()
    for _, f in war.soldiers do
        if not f.dead and not (war.rescue and war.rescue[f]) then
            local s = f.siege
            local order, leader = 2, nil
            for _, l in war.leaders do if l.here and l.lane == s.lane then leader = l order = l.order end end
            if leader and leader.f.dead or s.garrison then order = 2 end
            if order == 1 then goal(f, war.mode == "attack" and attack_push(s.lane, s.n) or push_spot(s.lane, s.n), nil)
            elseif order == 3 then
                local q = leader.f.pos
                goal(f, {x = q.x + file(s.n) / 40, y = 0, z = q.z + (s.n // 4 + 1) * C.rank_spacing_px / 40}, C.fall_back_leash_px, C.goal_radius_px // 2)
            else goal(f, war.mode == "attack" and attack_spot(s.lane, s.n) or hold_spot(s.lane, s.n), C.hold_leash_px) end
        end
    end
    if war.mode == "attack" then
        -- Sworn leaders march with an army that pushes.
        for _, f in war.others do if f.siege.kind == "sworn" and not f.dead then goal(f, attack_push(f.siege.lane, 0), nil) end end
    end
end
local function leader_of(p) if war then for _, l in war.leaders do if l.p == p and l.here then return l end end end return nil end
function Battle.order(p, n)
    local l = leader_of(p)
    if not l or not Battle.ORDERS[n] or war.over then return "You lead no soldiers now." end
    if l.order ~= n then
        l.order = n
        K.say(p, "Your battalion: " .. Battle.ORDERS[n], "good")
        K.cue("horn", p)
        give_goals()
    end
    return ""
end
function Battle.orders(p) local l = leader_of(p) return l and {now = l.order, list = Battle.ORDERS, lane = ({[0] = "left", "middle", "right"})[l.lane]} or nil end

-- ---- the end
local function lost_text(lost)
    local out = {}
    for _, k in {"grunt", "archer", "champion", "elite"} do
        local n = lost[k] or 0
        if n > 0 then table.insert(out, n .. " " .. K.title(k) .. (n > 1 and "s" or "")) end
    end
    return #out > 0 and "Soldiers lost: " .. table.concat(out, ", ") .. "." or "No soldier was lost."
end
local TITLE = {defend = {"The gate held", "The gate fell"}, attack = {"The gate fell: the land is taken", "The attack failed: the land is held"}, outpost = {"The raid is beaten", "The raid broke through"}}
local WHY = {gate = "The gate fell.", fallen = "The leader lay too long.", spent = "The army is spent.", clock = "The day is over: the attack is called off.", left = "You gave up the siege."}
function Battle.finish(won, why)
    if not war or war.over then return end
    war.over = won and "won" or "lost"
    local title = not won and war.mode == "defend" and why ~= "gate" and "The siege is lost" or TITLE[war.mode][won and 1 or 2]
    banner(title, won and "good" or "bad")
    local first = war.host
    local out = {}
    if war.real then
        if war.mode == "attack" then out = K.call("realm", "attack_done", first, won, war.lost) or {}
        elseif war.mode == "outpost" then out = K.call("realm", "defend_done", first, won, war.lost) or {}
        else out = K.call("realm", "battle_done", first, {won = won, threat = war.threat, lost = war.lost}) or {} end
    end
    local common = {}
    if why and not won then table.insert(common, WHY[why] or why) end
    local numbers = {{"Time", K.clock(war.t / 60)}, {"Kills", war.kills}, {war.mode == "attack" and "Their gate" or "The gate", math.ceil(war.gate / war.gate_max * 100) .. "%"}, {"Experience", "+0"}}
    if won and out.spoils then
        table.insert(numbers, {"Gold to the treasury", "+" .. out.spoils})
        table.insert(numbers, {"Renown", "+" .. (out.renown or 0)})
    end
    if not won and (out.repair or 0) > 0 then table.insert(common, string.format("Repairs: %d gold from the treasury.", out.repair)) end
    table.insert(common, lost_text(war.lost))
    if won and war.mode == "defend" and war.threat < C.max_threat and (out.opened or war.open == war.threat) then table.insert(common, string.format("Threat %d is open.", war.threat + 1)) end
    everyone(function(p, l)
        K.cue(won and "jingle_victory" or "jingle_defeat", p)
        K.call("hud", "boss", p, nil)
        local loot, xp = {}, l.xp
        if won then
            local depth = at(C.chest_depth, war.threat)
            loot = K.call("loot", "chest", p, {source = "battle", level = war.enemy_level, monster_level = war.enemy_level, depth = depth,
                bonus = {gear_rolls = C.chest_extra_gear_rolls, jewel_rolls = C.chest_extra_jewel_rolls, gold_percent = C.chest_gold_percent}}) or {}
            xp += K.chest_xp(war.enemy_level, depth, l.level, C.kill_xp_bonus_percent)
            K.call("quests", "bump", p, "sieges_won", 1, war.mode)
        end
        xp = floor(xp)
        if xp > 0 then K.call("sheet", "xp", p, xp) end
        local mine = table.clone(numbers)
        mine[4] = {"Experience", "+" .. xp}
        game.after(2.5, function()
            if l.here then K.result(p, {title = title, won = won, lines = table.clone(common), loot = loot, numbers = mine, buttons = {{id = "leave", text = "Leave"}}}, function() Go.home(p, "battle") end) end
        end)
    end)
end
local function check_end(ticks)
    if war.gate <= 0 then return Battle.finish(war.mode == "attack", "gate") end
    local up, longest = 0, 0
    for _, l in war.leaders do
        if standing(l) then up += 1 l.down = 0 elseif l.here then l.down += ticks longest = math.max(longest, l.down) end
    end
    if up == 0 and longest >= C.tombstone_ticks then return Battle.finish(false, "fallen") end
    if war.mode == "attack" then
        if up == 0 and #war.reserve == 0 and alive(war.soldiers) == 0 then return Battle.finish(false, "spent") end
        if war.t >= C.attack_clock_ticks then return Battle.finish(false, "clock") end
    else
        if war.t >= C.clock_ticks and not war.push then war.push = true banner("Out of time: they push the gate down", "bad") end
        if #war.queue == 0 and alive(war.foes) == 0 then return Battle.finish(true) end
    end
end
local function falls()
    for id, f in war.soldiers do
        if f.dead and not f.siege.counted then
            f.siege.counted, f.siege.gone_at = true, war.t + C.corpse_ticks
            if not f.siege.garrison then war.lost[f.siege.kind] = (war.lost[f.siege.kind] or 0) + 1 end
        end
        if f.siege.gone_at and war.t >= f.siege.gone_at then war.soldiers[id] = nil K.remove(f) end
    end
    for id, f in war.foes do
        if f.dead and not f.siege.counted then
            f.siege.counted, f.siege.gone_at = true, war.t + C.corpse_ticks
            war.kills += 1
            local rank = f.siege.kind == "archer" and "grunt" or f.siege.kind == "warlord" and "fighter" or f.siege.kind
            everyone(function(p, l)
                l.xp += K.kill_xp(rank, war.enemy_level, l.level, size(), C.kill_xp_bonus_percent)
                K.call("quests", "bump", p, "kill", 1, {race = f.race, rank = rank, mode = "battle"})
            end)
        elseif not f.dead and f.siege.counted then f.siege.counted, f.siege.gone_at = nil, nil    -- bones that got up
        end
        if f.siege.gone_at and war.t >= f.siege.gone_at then war.foes[id] = nil K.remove(f) end
    end
end
local function clear()
    if not war then return end
    local w = war
    war = nil
    for _, list in {w.soldiers, w.foes, w.others} do for _, f in list do if F.of(f.id) == f then K.remove(f) end end end
    if w.gate_f then F.remove(w.gate_f) if game.entity(w.gate_f.id) then game.remove(w.gate_f.id) end end
    if w.gate_prop then game.remove(w.gate_prop) end
    if Foes.clear then Foes.clear(PLACE) end
end

-- ---- coming and going
local function sit(p)
    local taken = {}
    for _, l in war.leaders do if l.here then taken[l.lane] = true end end
    local lane = 1
    for _, l in lanes() do if not taken[l] then lane = l break end end
    local pos = war.mode == "attack" and attack_spot(lane, 0) or hold_spot(lane, 0)
    pos.z -= 2 * C.rank_spacing_px / 40
    pos.x += #war.leaders >= 3 and 1.6 or 0
    local l = {p = p, here = true, lane = lane, order = war.mode == "attack" and C.attack_default_order or C.default_order, down = 0, xp = 0, level = K.level(p)}
    l.f = K.enter(p, PLACE, K.mine(p), pos, war.mode == "attack" and -math.pi / 2 or math.pi / 2)
    table.insert(war.leaders, l)
    K.hud(p, "mode_hint", "T: an order for your battalion: Push, Hold or Fall back to me.")
    game.after(12, function() if l.here then K.hud(p, "mode_hint", nil) end end)
    return l
end
local function refuse(party, text)
    for _, p in party.members do
        K.say(p, text, "bad")
        game.after(.2, function() Go.home(p, "closed") end)
    end
end
function Battle.enter(party, opts)
    F, Foes, AI, R = K.part("fight"), K.part("foes"), K.part("ai"), K.part("realm")
    if war then
        local here = 0
        for _, l in war.leaders do if l.here then here += 1 end end
        if here == 0 or war.over then clear() end
    end
    if war then
        for _, p in party.members do sit(p) end
        return
    end
    local host = party.leader
    local kit = opts.kit
    local real = not opts.free
    if not kit and real then
        if opts.mode == "attack" and opts.territory then kit = R.attack and R.attack(host, opts.territory)
        elseif opts.mode == "outpost" or opts.mode == "defend" and not opts.threat then kit = R.defend and R.defend(host)
        else kit = R.army_kit and R.army_kit(true) end
        if not kit then return refuse(party, "There is no siege to fight now.") end
    end
    kit = kit or {army = {}}
    local mode = kit.mode or "defend"
    local foe = kit.defender or kit.outpost or {}
    local total = 0
    for _, p in party.members do total += K.level(p) end
    local level = total // #party.members
    local threat = clamp(foe.threat or opts.threat or 1, 1, C.max_threat)
    if mode == "defend" and real and threat > (kit.open or C.max_threat) then return refuse(party, "That threat is not open yet.") end
    war = {t = 0, mode = mode, host = host, real = real, threat = threat, race = foe.race or opts.race or RACES[math.random(#RACES)], level = level, enemy_level = (foe.level or 0) > 0 and clamp(foe.level, 1, C.enemy_level_cap) or Battle.enemy_level(level, threat),
        soldier_level = math.max(1, level + (kit.soldier_level or 0)), archer_percent = kit.archer_percent or 100, open = kit.open, leaders = {}, soldiers = {}, foes = {}, others = {}, reserve = {}, defence = {}, queue = {}, lost = {}, kills = 0, spawned = 0,
        next_ally = 0, next_foe = 0, wave = 0, waves = 0, n = 0, territory = kit.territory}
    for _, p in party.members do sit(p) end
    fort(mode == "attack" and war.race or "kingdom")
    K.figures(war.race, table.unpack(Foes.roster(war.race)))
    -- Archers on the wall's inner side may stand there; nobody else passes the front.
    K.field(PLACE, CENTRE, {x = C.field_half_x_px / 40, z = C.field_half_y_px / 40}, function(x, z, r) return z - r < FORT.z + 1 and z > FORT.z end)
    if mode == "attack" then make_gate(100 + LEVELS_WALLS * (foe.walls or 0))
    elseif mode == "outpost" then make_gate(at(C.fort_gate_percent, clamp(foe.fort or 0, 0, C.max_fort) + 1) + (kit.gate_percent or 100) - (K.part("realm").perk and K.part("realm").perk("gate") or 100))
    else make_gate(kit.gate_percent or 100) end
    local order = lanes()
    for b, kinds in Battle.battalions(kit.army or {}) do for n, kind in kinds do reserve(war.reserve, kind, order[b], n - 1) end end
    local tower = DB.get("kingdom/castle_config").watchtower_archers
    if mode == "attack" then
        for b, kinds in Battle.battalions(scaled(Battle.garrison(threat), type(foe.soldiers) == "number" and foe.soldiers or 0)) do for n, kind in kinds do reserve(war.defence, kind, order[b], n - 1) end end
        wall_archers(tower[clamp(foe.watchtower or 0, 0, #tower - 1) + 1], 2)
    else
        if mode == "outpost" then
            local n = math.min(foe.garrison or 0, C.outpost_garrison_cap)
            local kinds, share = {}, C.outpost_garrison_split
            for k = 1, 3 do for _ = 1, n * (share[k] or 0) // 100 do table.insert(kinds, KINDS[k]) end end
            while #kinds < n do table.insert(kinds, "grunt") end
            for i, kind in kinds do table.insert(war.reserve, math.min(i, #war.reserve + 1), {kind = kind, lane = order[(i - 1) % 3 + 1], n = C.battalion_size + (i - 1) // 3, garrison = true}) end
            wall_archers(tower[clamp(at(C.fort_watch_level, clamp(foe.fort or 0, 0, C.max_fort) + 1), 0, #tower - 1) + 1], 1)
        else wall_archers(kit.archers or 0, 1) end
        make_queue(mode == "outpost" and foe.soldiers or nil)
    end
    local names = table.clone(kit.sworn or {})
    if type(foe.governor) == "table" then table.insert(names, 1, foe.governor) end
    sworn(names)
    step_in()
    give_goals()
    local title = K.title(war.race) .. "s"
    if war.race == "dragonkin" then title = "Dragonkin" end
    war.title = string.format(mode == "attack" and "Take the gate: %s, level %d" or mode == "outpost" and "Hold the land: %s, level %d" or "Defend the gate: %s, level %d", title, war.enemy_level)
    banner(war.title)
    K.cue("jingle_fight")
    everyone(function(p) K.call("sound", "music", p, "battle") end)
end
-- May a friend of q still come in?
function Battle.open(q)
    if not war or war.over or not leader_of(q) then return "The battle is over." end
    return ""
end
function Battle.leave(p, why)
    local l = leader_of(p)
    if l then
        local left = 0
        for _, o in war.leaders do if o.here and o ~= l then left += 1 end end
        if left == 0 and not war.over then Battle.finish(false, "left") end
        l.here = false
        if war.host == p then for _, o in war.leaders do if o.here then war.host = o.p break end end end
        if left == 0 then clear() end
    end
    K.exit(p)
end

-- ---- each tick
local function show()
    local n = alive(war.foes)
    local right = war.mode == "attack" and string.format("Defenders %d", n + #war.defence) or war.wave > 0 and string.format("Wave %d of %d   Enemies %d", war.wave, war.waves, n) or "They are coming"
    local time = K.clock(math.max(0, (war.mode == "attack" and C.attack_clock_ticks or C.clock_ticks) - war.t) / 60)
    everyone(function(p, l)
        K.hud(p, "mode_title", war.title)
        K.hud(p, "mode_clock", time)
        K.hud(p, "mode_right", right)
        K.hud(p, "mode_bar", war.gate / war.gate_max)
        K.hud(p, "mode_bar_text", war.mode == "attack" and "THEIR GATE" or "THE GATE")
        K.hud(p, "mode_order", "T  " .. Battle.ORDERS[l.order])
        if not standing(l) and not war.over then K.hud(p, "mode_hint", (alive(war.soldiers) > 0 and "Your soldiers raise you. " or "You have fallen. ") .. math.max(0, (C.tombstone_ticks - l.down) // 60) .. " s") l.told = true
        elseif l.told then l.told = nil K.hud(p, "mode_hint", nil) end
    end)
end
function Battle.tick(dt)
    if not war then return end
    war.n += 1
    if war.n % 6 == 0 then show() end
    if war.over then return end
    local began = game.clock()
    local ticks = math.max(1, floor(dt * 60 * Battle.speed + .5))
    war.t += ticks
    keep_gate(ticks)
    if war.n % 3 == 0 then falls() end
    step_in()
    if war.mode ~= "attack" then spawn_due() end
    if war.n % 10 == 0 then give_goals() end
    check_end(ticks)
    Battle.cost = Battle.cost * .95 + (game.clock() - began) * .05
end
function Battle.control(p, name, down)
    if name ~= "order" or not down or K.part("ui").has and K.part("ui").has("orders") then return end
    local l = leader_of(p)
    if l then Battle.order(p, l.order % 3 + 1) end
end
function Battle.start() Go = require("go") Go.register("battle", Battle) end
function Battle.state() return war end
return Battle
