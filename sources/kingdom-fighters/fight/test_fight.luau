-- world: none
-- The fight's own test, run by test.py in a copy of the game: chat "t <name>" runs one, every line it logs starts with PASS, FAIL or INFO.
local DB = require("db")
local F = require("fight")
local Player = require("player")
local U = require("units")
local T = {}
local seen, hurt, tests, me = {}, 0, {}, nil
for _, e in {"start", "active", "finish", "hit", "block", "heal", "buff", "unbuff", "stun", "cast", "interrupted", "shot", "shot_end", "ko", "revive", "telegraph", "telegraph_end", "evade", "summon", "refused", "tomb", "zone", "landed", "wall", "batted", "guard_broken", "loosed"} do
    F.on(e, function(...) seen[e] = (seen[e] or 0) + 1 seen[e .. "_last"] = {...} end)
end
F.on("hit", function(h) hurt += h.damage end)
local function say(ok, name, more) game.log((ok and "PASS " or "FAIL ") .. name .. (more and ": " .. tostring(more) or "")) end
local function reset() table.clear(seen) hurt = 0 end
local HOME = {x = 200, y = 60, z = 200}
local function floor_there()
    game.box({x = 170, y = 59, z = 170}, {x = 230, y = 60, z = 230}, "rock")
end
local made = {}
local function dummy(x, z, o)
    o = o or {}
    local race = DB.get("races/" .. (o.race or "goblin"))
    local pos = {x = HOME.x + x, y = 60, z = HOME.z + z}
    local id = game.spawn{kind = "foe", pos = pos, rig = "human"}
    local f = F.add(id, {team = o.team or "wild", place = "t", name = "dummy", level = 1, rank = o.rank or 0, race = "goblin", race_data = race, unit_data = DB.get("units/" .. (o.unit or "grunt")), radius = o.radius or 24, hp = o.hp or 5000, mana = 100, stamina = 100,
        dmg = 100, speed = 200, stats = {}, weapon = o.weapon or "@weapons/war_hammer/stonehead_hammer", dodge = "@actions/dodge", boss = o.boss, specials = o.specials, telegraphs = o.telegraphs, action_speed = o.action_speed})
    table.insert(made, f)
    return f
end
local function clean()
    for _, f in made do F.remove(f) if game.entity(f.id) then game.remove(f.id) end end
    made = {}
    F.clear("t")
    me.free_skills, me.free_supers = nil, nil
    F.renew(me)
    F.warp(me, HOME)
    me.yaw, me.shown_yaw = 0, 0
    reset()
end
-- Runs a list of {ticks to wait, fn} one after the other.
local function steps(list, i)
    i = i or 1
    local s = list[i]
    if not s then return end
    game.after(s[1] / 30, function()
        local ok, err = pcall(s[2])
        if not ok then say(false, "error", err) end
        steps(list, i + 1)
    end)
end
local function finish(name) game.log("DONE " .. name) end

function tests.setup()
    floor_there()
    local p = game.players()[1]
    me = Player.fighter(p)
    if not me then
        -- Reading the data the first time may take longer than a tick has.
        local S = require("sheet")
        pcall(function() if not S.char(p) then S.create(p, {name = "Ana", class = "barbarian", looks = {}}) end end)
        game.after(0.1, tests.setup)
        return
    end
    F.enter(me, "t", HOME)
    say(me ~= nil and me.max_hp >= 200, "a fighter from the sheet", me and me.max_hp .. " hp, " .. me.max_mana .. " mana, " .. me.max_stamina .. " stamina, armor " .. me.defense)
    finish("setup")
end
function tests.combo()
    clean()
    local d = dummy(1.3, 0)
    local press = function() F.press(me, "combo") F.release(me, "combo") end
    local list = {{1, press}}
    for i = 1, 30 do table.insert(list, {2, press}) end
    table.insert(list, {20, function()
        say((seen.hit or 0) >= 3, "Combo chains", (seen.hit or 0) .. " hits, " .. math.floor(hurt) .. " damage")
        say(d.hp < d.max_hp, "damage lands", d.max_hp - d.hp)
        say(me.sg > 0, "Super gauge fills", me.sg)
        say(seen.stun ~= nil, "a Grunt is stunned by poise", seen.stun)
        finish("combo")
    end})
    steps(list)
end
function tests.unique()
    clean()
    local d = dummy(1.3, 0)
    steps{{1, function() F.press(me, "unique") end}, {2, function() F.release(me, "unique") end},
        {45, function() say(seen.hit ~= nil and seen.start_last[2].slot == "unique", "a tap with a shield is the Unique", hurt) reset() F.press(me, "unique") end},
        {15, function() say(F.guarding(me), "held, it guards") local s = me.stamina F.start(d, DB.ref(d.weapon.light_attack), {dir = {x = -1, y = 0, z = 0}, slot = "combo"}) me.was = s end},
        {30, function() say((seen.block or 0) == 1 and me.stamina < me.was and me.hp == me.max_hp, "a blow is blocked for Stamina", me.was - me.stamina) F.release(me, "unique") end},
        {20, function() say(me.act == nil, "the guard drops") finish("unique") end}}
end
function tests.dodge()
    clean()
    local d = dummy(1.3, 0)
    local x
    steps{{1, function() x = me.pos.z F.press(me, "dodge", {x = 0, y = 0, z = 1}) end},
        {2, function() say(F.untouchable(me), "a dodge cannot be touched") say(F.hit(d, me, DB.ref(d.weapon.light_attack), {}) == nil, "a hit passes it") end},
        {14, function() say(math.abs(me.pos.z - x - 93 / 40) < 0.5, "a dodge goes 93 px", (me.pos.z - x) * 40) say(me.stamina < me.max_stamina, "and costs Stamina", me.max_stamina - me.stamina) finish("dodge") end}}
end
local function hold_cast(a, slot) me.specials[1] = a me.kit_version += 1 me.free_skills = true F.press(me, "special1", {x = 1, y = 0, z = 0}) F.release(me, "special1", {x = 1, y = 0, z = 0}) end
-- Every kind of projectile, by a Skill that has it.
local KINDS = {{"specials/boulder_toss", 3}, {"specials/arrow_rain", 3}, {"specials/burning_ground", 1}, {"specials/burning_familiar", 3}, {"specials/chain_lightning", 4}, {"supers/moon_reaver", 3}, {"specials/black_hole", 4}, {"supers/blizzard", 2},
    {"specials/circle_of_warding", 1}, {"specials/crusaders_charge", 4}, {"weapons/staff/staff_gravity_well", 4}, {"weapons/club/bramble_ring", 2}, {"weapons/sacred_mace/censer_incense", 1}, {"specials/familiar_tome", 2}, {"specials/shadow_clones", 3},
    {"supers/apocalypse_dragon", 3}, {"supers/sacred_flames", 2}, {"bosses/axel/slag", 8}, {"bosses/wyrm/fire_lane", 3}, {"bosses/mogrash/avalanche", 5}, {"bosses/malphas/verdict", 3}}
local function owner_of(path)
    local want = "@" .. path .. "_projectile"
    for _, g in {string.match(path, "^[^/]+")} do
        for _, p in DB.list(g) do local a = DB.get(p) if type(a) == "table" and (a.projectile == want) then return a, p end end
    end
    return nil
end
function tests.shots()
    clean()
    local list = {}
    for _, k in KINDS do
        table.insert(list, {1, function()
            clean()
            dummy(k[2], 0) F.walk(dummy(k[2] + 1, 0.6), k[1] == "weapons/club/bramble_ring" and 1 or 0, 0, 1)
            local a = owner_of(k[1]) or DB.get(k[1])
            if not a then say(false, "no such action", k[1]) return end
            me.has = a
            local act = F.start(me, a, {dir = {x = 1, y = 0, z = 0}, free = true})
            if not act then say(false, k[1] .. " does not start") end
        end})
        table.insert(list, {130, function()
            local n = seen.shot or 0
            say(n > 0 and ((seen.hit or 0) > 0 or (seen.zone or 0) > 0 or (seen.buff or 0) > 0 or F.zone_best(me, "refill_percent", 100) > 100), k[1], n .. " shots, " .. (seen.hit or 0) .. " hits, " .. math.floor(hurt) .. " damage, " .. (seen.shot_end or 0) .. " ended, " .. (seen.zone or 0) .. " beats, " .. (seen.wall or 0) .. " rubble")
        end})
    end
    table.insert(list, {1, function() finish("shots") end})
    steps(list)
end
function tests.rules()
    clean()
    local d = dummy(1.3, 0)
    local slow, burn = DB.get("statuses/slowed"), DB.get("statuses/burning")
    F.buff(d, slow, me)
    say(math.abs(F.total(d, "speed") - 0.6) < 0.01, "Slowed", F.total(d, "speed"))
    F.buff(d, burn, me)
    say(d.buffs.slowed == nil and d.buffs.burning ~= nil and F.total(d, "speed") == 1, "a new status takes the old one's place")
    F.buff(d, DB.get("statuses/rooted"), me)
    say(d.rooted, "Rooted")
    local hp = d.hp
    F.hurt(d, 100, me)
    say(hp - d.hp > 0 and hp - d.hp <= 100, "F.hurt goes through armor", hp - d.hp)
    d.barrier = 50
    F.hurt(d, 80, me, {true_damage = true})
    say(d.barrier == 0, "the Barrier takes it first")
    F.mod(d, "taken", "test", 2, 10)
    local before = d.hp
    F.hurt(d, 10, me)
    say(before - d.hp > 15, "a named change", before - d.hp)
    say(F.stun(d, 60, me) and d.stun == 60, "a stun")
    local h = F.hit(me, d, DB.get("specials/skull_cracker") or DB.get("specials/bull_rush"), {sure = true})
    say(h ~= nil and d.push_on ~= nil, "who is stunned is pushed", h and h.damage)
    local w = F.weapon(me)
    game.log("INFO damage of light, medium, heavy: " .. F.damage_of(me, DB.ref(w.light_attack)) .. " " .. F.damage_of(me, DB.ref(w.medium_attack)) .. " " .. F.damage_of(me, DB.ref(w.heavy_attack)))
    steps{{8, function()
        say(math.abs(F.total(d, "taken") - 1) < 0.01, "a named change ends")
        local friend = dummy(-1, 0, {team = "kingdom"})
        friend.player = friend.id
        local x = me.max_hp
        F.hurt(me, 1e6, d, {true_damage = true})
        friend.player = nil
        say(me.dead and me.tomb == 5 and seen.ko ~= nil, "a fall leaves a tombstone with a friend near")
        for i = 1, 5 do F.poke(me, friend) end
        say(not me.dead and math.abs(me.hp - math.floor(x * 0.3)) < 2 and me.safe ~= nil, "five hits raise it", me.hp)
    end}, {2, function()
        local c = dummy(2, 2, {specials = {"@specials/black_hole"}})
        c.weapon = DB.copy(c.weapon, {magic = true})
        F.press(c, "special1", {x = -1, y = 0, z = 0})
        say(c.act ~= nil and F.casting(c), "a cast begins", c.act and c.act.phase)
        F.hit(me, c, DB.get("specials/bramble_snare"), {sure = true})
        say(seen.interrupted ~= nil and c.act == nil and (c.cd.special1 or 0) >= 170, "an interrupt locks the slot", c.cd.special1)
        local g = dummy(-2, 2, {telegraphs = true, unit = "elite"})
        F.press(g, "unique", {x = 1, y = 0, z = 0})
        say(seen.telegraph ~= nil and g.act ~= nil, "an Elite's heavy blow is painted", g.act and g.act.wind)
        local b = dummy(-3, -2, {boss = true, rank = 3})
        F.buff(b, DB.get("statuses/rooted"), me)
        say(not b.rooted and not F.stun(b, 60) and not F.push(b, {x = 1, z = 0}, 50, 5), "a boss is not rooted, stunned or pushed")
        finish("rules")
    end}}
end
function tests.walls()
    clean()
    game.box({x = HOME.x + 3, y = 60, z = HOME.z - 4}, {x = HOME.x + 3.5, y = 63, z = HOME.z + 4}, "rock")
    local d = dummy(1.5, 0)
    F.walk(d, 1, 0, 1)
    F.warp(me, {x = HOME.x, y = 60, z = HOME.z + 2})
    steps{{45, function()
        say(d.pos.x < HOME.x + 2.6, "a monster stops at a wall", d.pos.x - HOME.x)
        F.walk(d, 0.7, 0.7, 1)
    end}, {30, function()
        say(d.pos.z > HOME.z + 1.5 and d.pos.x < HOME.x + 2.6, "and slides along it", d.pos.z - HOME.z)
        reset()
        F.start(me, DB.get("specials/boulder_toss"), {dir = {x = 1, y = 0, z = 0}, free = true, exact = true})
    end}, {60, function()
        local s = seen.shot_end_last
        say(s and s[2] == "wall" and s[1].pos.x < HOME.x + 3.1, "a shot ends at a wall", s and s[2])
        F.start(me, DB.get("specials/bull_rush"), {dir = {x = 1, y = 0, z = 0}, free = true, exact = true})
    end}, {40, function()
        say(me.pos.x < HOME.x + 3, "a charge stops at a wall", me.pos.x - HOME.x)
        game.box({x = HOME.x + 3, y = 60, z = HOME.z - 4}, {x = HOME.x + 3.5, y = 63, z = HOME.z + 4}, nil)
        finish("walls")
    end}}
end
function tests.more()
    clean()
    local S = require("sheet")
    local rows, w = S.damages(S.stats(me.id)), me.weapon
    for i, k in {"light_attack", "medium_attack", "heavy_attack", "unique"} do
        local n = F.damage_of(me, DB.ref(w[k]))
        say(math.abs(n - rows[i]) <= 1, "the sheet and the fight agree on " .. k, rows[i] .. " and " .. n)
    end
    local wall = F.wall("t", {x = HOME.x + 2, y = 60, z = HOME.z - 2}, {x = HOME.x + 2, y = 60, z = HOME.z + 2}, 36, 200)
    local d = dummy(4, 0)
    F.walk(d, -1, 0, 1)
    steps{{2, function() F.start(me, DB.get("specials/boulder_toss"), {dir = {x = 1, y = 0, z = 0}, free = true, exact = true}) end},
        {50, function()
            say(d.pos.x > HOME.x + 2.8, "a wall put up holds a monster", d.pos.x - HOME.x)
            say(seen.hit == nil and seen.shot_end_last and seen.shot_end_last[2] == "wall", "and stops a shot")
            F.start(me, DB.get("specials/bull_rush"), {dir = {x = 1, y = 0, z = 0}, free = true, exact = true})
        end}, {40, function() say(me.pos.x < HOME.x + 1.8, "and holds a player", me.pos.x - HOME.x) end},
        {30, function()
            say(#F.walls("t") == 0, "it falls when its time is up")
            clean()
            local a = DB.copy(DB.get("specials/benediction"), {cast_shape = 2, startup = 10, active = 4, channel_heal_percent = 50})
            me.hp = 50
            F.start(me, a, {slot = "special1", free = true})
            me.down.special1 = true
        end}, {80, function() say(me.act ~= nil and me.act.pulses == 2, "a channel holds and mends", me.hp) me.down.special1 = nil end},
        {40, function()
            say(me.act == nil, "and ends when it is let go")
            clean()
            F.start(me, DB.get("specials/black_hole"), {dir = {x = 1, y = 0, z = 0}, free = true, slot = "special1"})
            me.was = me.act and me.act.t
        end}, {10, function()
            say(F.press(me, "dodge", {x = 0, y = 0, z = 1}) and me.act.a.kind == 2, "a dodge leaves a cast")
        end}, {2, function() me.free_supers = true F.tick(0) F.press(me, "super") F.release(me, "super") say(me.act and me.act.slot == "super", "a Super leaves a dodge", me.act and me.act.slot) finish("more") end}}
end
-- Every Skill in the data runs once, in batches, each by its own fighter against a dummy.
function tests.all()
    clean()
    me.no_harm = true
    local acts, list = {}, {}
    for _, g in {"specials", "supers", "bosses", "uniques"} do
        for _, p in DB.list(g) do local a = DB.get(p) if type(a) == "table" and a._class == "ActionData" then table.insert(acts, {p, a}) end end
    end
    local n, idle = 0, {}
    for i = 1, #acts, 16 do
        table.insert(list, {1, function()
            clean()
            me.no_harm = true
            for k = i, math.min(i + 15, #acts) do
                local x, z = ((k - i) % 4) * 6 - 10, math.floor((k - i) / 4) * 6 - 10
                local d = dummy(x, z, {team = "k" .. k, hp = 1e6, dmg = 100})
                local foe = dummy(x + 1.6, z, {team = "x" .. k, hp = 1e6})
                F.hostile = function(a, b) return a ~= b and (a.team == string.gsub(b.team, "x", "k") or b.team == string.gsub(a.team, "x", "k")) and a.team ~= b.team end
                d.weapon = DB.copy(d.weapon, {magic = true, holy = true, ranged = true})
                if F.start(d, acts[k][2], {dir = {x = 1, y = 0, z = 0}, free = true, target = foe}) then n += 1 else table.insert(idle, acts[k][1]) end
            end
        end})
        table.insert(list, {70, function() end})
    end
    local plain = F.hostile
    table.insert(list, {1, function() F.hostile = plain me.no_harm = nil say(n == #acts, "every Skill runs", n .. " of " .. #acts .. " " .. table.concat(idle, " ")) clean() finish("all") end})
    steps(list)
end
function tests.stress()
    clean()
    me.no_harm = true
    local all, a = {}, DB.get("specials/boulder_toss")
    for i = 1, 39 do
        local d = dummy(math.cos(i) * (3 + i % 7), math.sin(i) * (3 + i % 7), {hp = 1e6, team = i % 2 == 0 and "wild" or "other", specials = {"@specials/boulder_toss"}})
        table.insert(all, d)
    end
    local list, most, sum, n = {}, 0, 0, 0
    local bolt = DB.get("specials/creeping_sigil_projectile")
    for t = 1, 150 do
        table.insert(list, {1, function()
            for i, d in all do
                F.walk(d, math.cos(i + t / 20), math.sin(i + t / 20), 1)
                if (i + t) % 20 == 0 then F.press(d, "combo") F.release(d, "combo") end
            end
            while #F.zones("t") < 60 do local d = all[math.random(1, #all)] F.shot(d, a, bolt, d.pos, {x = math.random() - 0.5, y = 0, z = math.random() - 0.5}, {damage = 1}) end
            if t > 10 then most, sum, n = math.max(most, T.last or 0), sum + (T.last or 0), n + 1 end
        end})
    end
    table.insert(list, {1, function()
        me.no_harm = nil
        local mean = sum / n
        say(mean < 15, "40 fighters and 60 shots", string.format("%.2f ms a tick, at most %.2f; %d hits", mean, most, seen.hit or 0))
        clean()
        finish("stress")
    end})
    steps(list)
end
function tests.watch() reset() finish("watch") end
function tests.tell()
    for _, e in {"start", "hit", "shot", "block", "finish"} do game.log("INFO " .. e .. " " .. (seen[e] or 0)) end
    local a = me.act
    game.log("INFO slot " .. tostring(seen.start_last and seen.start_last[2].slot) .. " yaw " .. math.deg(me.yaw) .. " pos " .. me.pos.x .. " " .. me.pos.z .. " act " .. tostring(a and a.slot) .. " stamina " .. me.stamina)
    finish("tell")
end
function tests.aimed() say(math.abs(math.deg(me.yaw) - 90) < 15 and seen.start ~= nil, "the pointer aims", math.deg(me.yaw)) finish("aimed") end
function tests.auto()
    clean()
    dummy(1.5, 0)
    Player.auto(me.id, 15)
    steps{{150, function() Player.auto(me.id, 0) say((seen.start or 0) > 3 and (seen.hit or 0) > 3, "Auto Combat fights", (seen.start or 0) .. " actions, " .. (seen.hit or 0) .. " hits") finish("auto") end}}
end
function tests.target() clean() dummy(1.3, 0) dummy(0, 4) finish("target") end

-- fight's tick is timed from outside.
local tick = F.tick
function F.tick(dt)
    local t = game.clock()
    tick(dt)
    T.last = game.clock() - t
end
function T.chat(p, text)
    local name = string.match(text, "^t (%w+)")
    if name and tests[name] then
        local ok, err = pcall(tests[name])
        if not ok then say(false, name, err) finish(name) end
    end
end
return T
