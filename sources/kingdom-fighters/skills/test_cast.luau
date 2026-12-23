-- Test only: every Skill of every class is cast at a row of dummies, plain, with its default tree and with each capstone;
-- logs what each cast did ("CAST ..."), then what did nothing and which capstones changed nothing.
-- With `gear` in test_only: every weapon Unique with and without its rule, every boss unique and every set bonus with and without it.
local DB = require("db")
local U = require("units")
local F = require("fight")
local Fx = require("skills_fx")
local B = require("sk_bake")
local ONLY = require("test_only")
local T = {done = false}
local STATS = {strength = 40, intelligence = 40, dexterity = 40, spirit = 40, vitality = 30, carry_weight = 20}
local COLUMNS = 24
local cases, running, results, slot_free = {}, {}, {}, {}
local cost_max, cost_sum, cost_n = 0, 0, 0
for i = 1, COLUMNS do slot_free[i] = true end

local function short(path) return (string.gsub(string.gsub(path, "^res://data/", ""), "%.tres$", "")) end
local function add_cases()
    for class, pool in DB.json("skill_pools") do
        if type(pool) ~= "table" or not pool.special or ONLY.class and ONLY.class ~= class then continue end
        for _, kind in {"special", "super", "ultimate"} do
            for _, res in pool[kind] or {} do
                local path = short(res)
                local short_name = string.match(path, "[^/]+$")
                if ONLY.skill and not string.find(path, ONLY.skill, 1, true) and not string.find(ONLY.skill, "," .. short_name .. ",", 1, true) then continue end
                local sets = {{"plain", {}}}
                if not ONLY.plain then
                    for _, n in B.nodes(B.live(path) or {}) do if n.capstone and (not ONLY.node or string.find(ONLY.node, "," .. n.id .. ",", 1, true)) then table.insert(sets, {n.id, {n.id}}) end end
                    table.insert(sets, {"default", B.live(path) and B.effective(B.live(path), {}, 20) or {}})
                end
                for _, s in sets do table.insert(cases, {class = class, path = path, name = s[1], picks = s[2], super = kind ~= "special"}) end
            end
        end
    end
    -- What the bosses teach has no tree: cast as it is.
    if not ONLY.class and not ONLY.skill then
        for _, race in DB.json("trophy_skills").races do
            for _, x in race.steps do table.insert(cases, {class = "barbarian", path = short(x.skill), name = "trophy", picks = {}, super = string.find(x.skill, "/supers/", 1, true) ~= nil}) end
        end
    end
    table.sort(cases, function(a, b) return a.path < b.path or a.path == b.path and a.name < b.name end)
end

local GEAR_ON = {barbarian = "weapons/war_hammer/stonehead_hammer", crusader = "weapons/censer_flail/censer_flail", ranger = "weapons/kestrel_knives/poacher_knives"}
local GEAR_SKILLS = {barbarian = {"@specials/skull_cracker", "@specials/war_stomp", "@specials/gut_hook"}, scholar = {"@specials/frost_circle", "@specials/psalm_of_mending", "@specials/familiar_tome"},
    wizard = {"@specials/spirit_owl", "@specials/frost_circle", "@specials/ember_motes"}, gladiator = {"@specials/arena_rush", "@specials/hatchet_toss", "@specials/net_throw"}}
local function add_gear()
    local function pair(class, path, c)
        for _, with in {true, false} do
            local x = table.clone(c)
            x.class, x.path, x.name, x.gear, x.picks = class, path, with and "with" or "plain", true, {}
            if not with then x.uniques, x.rules, x.strip = nil, nil, true end
            table.insert(cases, x)
        end
    end
    for _, path in DB.list("weapon_moves") do
        local set = DB.get(path)
        local weapon
        for _, w in DB.list("weapons") do
            local x = DB.get(w)
            if not weapon and type(x) == "table" and x.unique and x.light_attack and set.uniques and x.unique == set.uniques[1] then weapon = w end
        end
        if weapon then for _, u in set.uniques do
            local ruled = false
            for k in DB.ref(u) do if type(k) == "string" and string.sub(k, 1, 4) == "sig_" then ruled = true end end
            if ruled then pair("barbarian", "unique " .. string.sub(u, 2), {weapon = weapon, move = u}) end end elseif set.uniques then game.log("no weapon for " .. path) end
    end
    for _, u in DB.get("loot/uniques").uniques do
        u = DB.ref(u)
        pair(u.archetype, "boss " .. u.effect, {uniques = {[u.effect] = {id = u.id, values = u.values}}, weapon = u.effect == "mirror_wall" and GEAR_ON.crusader or nil})
    end
    for _, cut in DB.get("loot/cut_table").cuts do
        cut = DB.ref(cut)
        for _, k in {"two", "four"} do
            local rule = cut["bonus_" .. k .. "_rule"]
            if rule and rule ~= "" then pair(cut.archetype, "cut " .. rule .. " " .. cut.id, {rules = {[rule] = cut["bonus_" .. k .. "_values"]}, weapon = GEAR_ON[cut.archetype], full = cut.archetype}) end
        end
    end
    if ONLY.skill then for i = #cases, 1, -1 do if not string.find(cases[i].path, ONLY.skill, 1, true) then table.remove(cases, i) end end end
end
do
    local prepare = F.prepare
    -- Without its rule a Unique is only its hit.
    function F.prepare(f, slot, a)
        a = prepare(f, slot, a)
        if not f.bare then return a end
        local c = DB.copy(a)
        for k in a do if type(k) == "string" and string.sub(k, 1, 4) == "sig_" then c[k] = nil end end
        return c
    end
end

local by_place, EAST = {}, {x = 1, y = 0, z = 0}
local function dummy(c, name, team, x, z, spec)
    local pos = {x = c.x + x / 40, y = 0, z = z / 40}
    local id = game.spawn{kind = "dummy", name = "", pos = pos}
    local s = {team = team, place = c.place, name = name, level = 20, rank = 0, hp = 200000, mana = 100, stamina = 100, speed = 200, radius = 24, dmg = 100, stats = STATS, dodge = "@actions/dodge"}
    for k, v in spec or {} do s[k] = v end
    local f = F.add(id, s)
    f.pos.x, f.pos.y, f.pos.z = pos.x, 0, pos.z
    table.insert(c.all, f)
    return f
end
-- What the texts of a tree speak of is what its Skill needs to meet.
local function needs(path)
    local text = ""
    for _, n in B.nodes(B.live(path)) do if n.capstone then text ..= n.text end end
    local ills = {}
    for word, id in {Staggered = "staggered", pinned = "rooted", netted = "rooted", held = "rooted", Burning = "burning", Bleeding = "bleeding", Poisoned = "poisoned", blinded = "slowed"} do if string.find(text, word, 1, true) then table.insert(ills, id) end end
    table.sort(ills)
    return ills, string.find(text, "Mark", 1, true) ~= nil, string.find(text, "familiar", 1, true) ~= nil, string.find(text, "again within", 1, true) ~= nil
end
local function begin(c, i)
    c.column, c.x, c.place, c.all, c.t = i, 100 * i, "test" .. i, {}, 0
    c.log = {damage = 0, bites = 0, hits = 0, heal = 0, heals = 0, shots = 0, stuns = 0, marks = 0, taunts = 0, walls = 0, kos = 0, states = {}, span = 0, seen = {}}
    by_place[c.place] = c
    F.arena(c.place, {blocked = function(x, z, r) return math.abs(x - c.x) > 24 or math.abs(z) > 24 end, ground = function() return 0 end})
    local arch = DB.get("archetypes/" .. c.class)
    local plan, weapon = {}, arch.weapons[1]
    if c.gear then
        weapon = c.weapon and DB.get(c.weapon) or weapon
        if c.move then weapon = DB.copy(DB.ref(weapon), {unique = c.move}) end
    else plan[DB.get(c.path).id] = {picks = c.picks, level = 20} end
    c.me = dummy(c, "me", "kingdom", 0, 0, {class = c.class, weapon = weapon, hp = 1000, mana = 1000, specials = c.gear and (GEAR_SKILLS[c.class] or arch.starter_specials) or not c.super and {"@" .. c.path} or {}, supers = c.super and {"@" .. c.path} or {},
        sheet = {class = c.class, plan = plan, lines = {}, rules = c.rules or {}, uniques = c.uniques or {}}})
    c.me.bare = c.strip
    c.me.hp, c.me.sg, c.me.yaw = 600, 300, 0
    c.friend = dummy(c, "friend", "kingdom", -60, 40, {hp = 1000, weapon = arch.weapons[1], sheet = {plan = {}, lines = {}, rules = {}, uniques = {}}})
    c.friend.hp = 100
    c.foe = dummy(c, "near", "wild", 70, 0)
    c.second = dummy(c, "second", "wild", 130, 45)
    dummy(c, "far", "wild", 230, -20)
    dummy(c, "grunt", "wild", 60, 45, {hp = 40, unit_data = {}})
    c.weak = dummy(c, "weak", "wild", 85, -60, {hp = 30})
    if not c.gear then
        c.ally = dummy(c, "ally", "kingdom", 110, 20, {hp = 1000, weapon = arch.weapons[1], sheet = {plan = {}, lines = {}, rules = {}, uniques = {}}})
        c.ally.hp = 200
        c.me.specials[2] = Fx.live(DB.ref(arch.starter_specials[(select(3, needs(c.path)) or c.class == "scholar" or c.class == "monk") and 1 or 2]))
        c.ills, c.wants_mark, _, c.wants_again = needs(c.path)
        if c.class == "assassin" then
            for _, p in DB.list("specials") do
                local x = DB.get(p)
                local q = type(x) == "table" and x._class == "ActionData" and DB.ref(x.projectile)
                if q and q.shade then F.shot(c.me, B.live(p), nil, {x = c.foe.pos.x, y = 0, z = 1}, EAST, {ticks = 600}) break end
            end
        end
    end
    c.big = dummy(c, "boss", "wild", 190, 100, {rank = 3, boss = true})
    c.start = {x = c.me.pos.x, z = c.me.pos.z}
end
local function finish(c)
    local l, m = c.log, c.me
    l.moved = math.floor(U.dist(m.pos, c.start) * 40)
    if not c.gear then l.barrier, l.mana, l.hp, l.sg = math.floor(m.barrier), math.floor(m.mana), math.floor(m.hp), math.floor(m.sg) end
    local where = {}
    for _, f in c.all do table.insert(where, math.floor(f.pos.x * 40 - c.x * 40 + 0.5) .. "/" .. math.floor(f.pos.z * 40 + 0.5)) end
    l.where = table.concat(where, " ") .. " " .. l.span .. " " .. table.concat(l.seen, " ")
    F.clear(c.place)
    for _, f in c.all do if not f.gone then F.remove(f) end if game.entity(f.id) then game.remove(f.id) end end
    by_place[c.place] = nil
    slot_free[c.column] = true
    -- Only the numbers stay: hundreds of fighters with their Skills would not fit in the scripts' memory.
    c.all, c.me, c.friend, c.foe, c.weak, c.second, c.big, c.ally = {}, nil, nil, nil, nil, nil, nil
    table.insert(results, c)
end
local function cast(c)
    local m = c.me
    if m.dead then return end
    local slot = c.super and "super" or "special1"
    m.mana, m.sg, m.stamina = 1000, 300, 100
    m.yaw = 0
    local a = F.action_of(m, slot)
    if not a then c.log.none = true return end
    F.press(m, slot, {x = 1, y = 0, z = 0})
    if not m.act then c.log.refused = (c.log.refused or 0) + 1 end
end
-- With `close` in test_only: everybody stands together, the enemy is almost down, and the Skill comes once.
local function close_step(c)
    c.t += 1
    local t, m = c.t, c.me
    local slot = c.super and "super" or "special1"
    if t == 1 then
        c.friend.hp, m.hp = 150, 600
        for i, f in {c.foe, c.ally, c.friend, c.second} do F.warp(f, {x = m.pos.x + 0.5 + i * 0.35, y = 0, z = i == 1 and 0 or (i % 2 * 2 - 1) * 0.6}) end
        c.foe.max_hp, c.foe.hp, c.foe.rank = 3000, 900, 0
        c.second.max_hp, c.second.hp = 3000, 900
        for _, ill in c.ills do F.buff(c.foe, DB.get("statuses/" .. ill), m, {ticks = 900}) end
        if c.wants_mark then F.mark(c.foe, 10, 900, 20, m) F.mark(c.second, 10, 900, 20, m) end
        F.hurt(c.friend, 40, c.big, {true_damage = true})
    elseif t == 4 then cast(c) m.mana = 300 m.sg = 20
    elseif t == 80 and c.foe.dead == false then for _, ill in c.ills do F.buff(c.foe, DB.get("statuses/" .. ill), m, {ticks = 200}) end
    elseif t == 60 or t == 84 or t == 92 or t == 100 then F.press(m, "combo", EAST)
    elseif t == 88 and not c.friend.dead and not c.foe.dead then F.hit(c.foe, c.friend, DB.ref(m.weapon.light_attack), {damage = 40})
    elseif t == 110 then for _, f in {c.foe, c.second} do if not f.dead and not m.dead then f.hp = 1 F.hit(m, f, DB.ref(m.weapon.light_attack), {sure = true}) end end
    elseif t == 112 or t == 160 or t == 230 then table.insert(c.log.seen, table.concat({math.floor(m.mana), math.floor(m.sg), math.floor(c.friend.hp), tostring(m.cd[slot] ~= nil), math.floor(m.hp)}, " "))
    elseif t == 118 then m.cd = {} F.press(m, "special2", EAST)
    elseif t >= 240 then return true end
    return false
end
-- What the row lives through: the Skill, a blow back, a Combo, the Skill again.
local function step(c)
    c.t += 1
    local t, m = c.t, c.me
    if t == 2 then cast(c)
    elseif t == 70 or t == 82 then if not m.dead and not c.foe.dead then F.hit(c.foe, m, DB.get("actions/light_attack") or DB.ref(m.weapon.light_attack), {damage = 60}) end
    elseif t >= 40 and t < 60 then F.walk(c.foe, 1, 0, 1)
    elseif t == 64 or t == 150 then F.walk(c.foe, 0, 0) if not c.foe.dead then F.warp(c.foe, {x = m.pos.x + 1.6, y = 0, z = m.pos.z}) end
    elseif t == 24 then m.yaw = 0 F.press(m, "special2", EAST)
    elseif t == 88 or t == 128 or t == 146 then
        if t == 128 then c.foe.hp = 90000 F.warp(c.foe, {x = m.pos.x + 1.6, y = 0, z = m.pos.z}) end
        local ill = c.ills and (c.ills[t == 88 and 2 or 1] or c.ills[1])
        c.foe.root_immune = nil
        if ill and not c.foe.dead then F.buff(c.foe, DB.get("statuses/" .. ill), m, {ticks = 80}) end
        if c.wants_mark and not c.foe.dead then F.mark(c.foe, 10, 300, 20, m) end
    elseif t == 133 then F.hit(c.foe, c.friend, DB.ref(m.weapon.light_attack), {damage = 40}) table.insert(c.log.seen, tostring(c.friend.hp))
    elseif t == 131 and not m.dead then F.hit(c.foe, m, DB.ref(m.weapon.light_attack), {damage = 60})
    elseif t == 230 then table.insert(c.log.seen, m.mana .. " " .. m.sg .. " " .. (m.own_buff and m.buffs[m.own_buff] and m.buffs[m.own_buff].left or 0))
    elseif t == 245 then F.hurt(m, 1e6, c.big, {true_damage = true}) table.insert(c.log.seen, tostring(m.dead))
    elseif t == 20 or t == 135 then table.insert(c.log.seen, (m.cd[c.super and "super" or "special1"] or 0) .. " " .. (m.unseen or 0) .. " " .. m.hp)
    elseif t == 172 then if not c.foe.dead and not m.dead then F.hit(m, c.foe, DB.ref(m.weapon.light_attack), {damage = 1e8, sure = true}) end
    elseif t == 178 then table.insert(c.log.seen, (m.cd[c.super and "super" or "special1"] or 0) .. " " .. m.mana)
    elseif t == 215 then m.yaw = 0 F.press(m, "special2", EAST)
    elseif t == 90 or t == 100 or t == 110 or t == 155 or t == 163 then m.yaw = 0 F.press(m, "combo", {x = 1, y = 0, z = 0})
    elseif t == 130 then m.cd = {} m.queued = nil cast(c) m.mana = math.min(m.mana, 500) m.sg = math.min(m.sg, 20)
    elseif t == 149 and c.wants_again then m.cd = {} F.press(m, "special1", EAST)
    elseif t == 152 then F.release(m, c.super and "super" or "special1", {x = 1, y = 0, z = 0})
    elseif t == 176 and not c.friend.dead then F.hurt(c.friend, 5000, c.foe, {true_damage = true})
    elseif t >= 280 then return true end
    return false
end

local GEAR = {
    [2] = {"unique"}, [60] = {"unique", true}, [90] = {"combo"}, [100] = {"combo"}, [110] = {"combo"}, [125] = {"unique"}, [128] = {"unique", true}, [140] = {"unique"}, [142] = {"unique", true},
    [160] = {"dodge"}, [175] = {"special1"}, [205] = {"special2"}, [235] = {"special3"}, [262] = {"block"}, [285] = {"block", true}, [290] = {"special1"}, [320] = {"combo"}, [330] = {"unique"}, [332] = {"unique", true}, [336] = {"dodge"}, [346] = {"unique"}, [348] = {"unique", true}, [356] = {"combo"}, [362] = {"combo"}, [372] = {"combo"},
}
local function gear_step(c)
    c.t += 1
    local t, m = c.t, c.me
    m.cd = {}
    if t == 4 then m.mana = 500 end
    if t == 62 then c.foe.brain = {f = c.foe, threat = {}, taunt = 9999, taunt_by = m, target = m} end
    if t == 86 or t == 170 or t == 230 or t == 286 then F.mark(c.foe, 10, 200, 20, m) end
    if t == 200 then F.warp(c.second, {x = m.pos.x + 1.7, y = 0, z = m.pos.z + 0.9}) F.warp(c.big, {x = m.pos.x + 1.7, y = 0, z = m.pos.z - 0.9}) end
    c.log.most = math.max(c.log.most or 0, m.barrier, c.friend.barrier)
    if t % 40 == 0 then m.stamina = 90 end
    if t == 1 then c.friend.max_hp, c.friend.base_hp, c.friend.hp = 5000, 5000, 1500 end
    local g = GEAR[t]
    if g and not m.dead then
        m.yaw = 0
        if g[2] then F.release(m, g[1], EAST) else F.press(m, g[1], EAST) end
    end
    if t == 340 then
        for i = -3, 3 do
            local w = dummy(c, "weak2", "wild", (m.pos.x - c.x) * 40 + 55 + math.abs(i) * 4, m.pos.z * 40 + i * 14, {hp = 15})
            F.mark(w, 10, 600, 0, m)
            F.buff(w, DB.get("statuses/" .. (i < 0 and "burning" or "poisoned")), m, {ticks = 600})
        end
    end
    if t % 45 == 20 and not c.foe.act then F.warp(c.foe, {x = m.pos.x + 1.6, y = 0, z = m.pos.z}) c.foe.yaw = math.pi F.start(c.foe, c.foe.weapon.light_attack, {free = true, dir = {x = -1, y = 0, z = 0}}) end
    local ill = ({[85] = "bleeding", [118] = "slowed", [168] = "burning", [232] = "bleeding", [288] = "slowed"})[t]
    if ill then F.buff(c.foe, DB.get("statuses/" .. ill), m, {ticks = 200}) end
    if t == 122 then F.start(c.second, "@specials/arcane_bolt", {free = true}) c.second.hp = 40000 end
    if t == 170 then m.mana, m.hp = 500, 250 c.foe.hp = 40000 end
    if t % 15 == 0 then table.insert(c.log.seen, table.concat({math.floor(m.mana), math.floor(m.stamina), math.floor(m.hp), math.floor(m.barrier), math.floor(m.sg), math.floor(c.friend.hp), math.floor(c.friend.barrier), math.floor(c.foe.poise or 0)}, " ")) end
    if (t == 118 or t == 325) and not c.friend.dead then F.warp(c.friend, {x = m.pos.x + 0.8, y = 0, z = m.pos.z + 1}) F.buff(c.friend, DB.get("statuses/burning"), c.foe, {ticks = 300}) end
    if t % 45 == 40 and not c.friend.dead then F.hit(c.foe, c.friend, DB.ref(c.foe.weapon.light_attack), {damage = 30}) end
    if t == 352 or t == 364 then c.foe.stun, c.foe.stamina = nil, 100 F.start(c.foe, DB.ref(DB.get(GEAR_ON.crusader).defense), {free = true, force = true}) end
    if t == 384 then F.press(m, "combo", EAST) end
    if t == 396 then F.hurt(c.foe, 1e7, m, {true_damage = true}) end
    if t % 60 == 30 and not c.friend.dead then F.hit(c.second, c.friend, DB.ref(c.foe.weapon.light_attack), {damage = 20}) end
    if t == 398 then c.log.hp, c.log.mana, c.log.barrier, c.log.friend = math.floor(m.hp), math.floor(m.mana), math.floor(m.barrier), math.floor(c.friend.hp) end
    if (t == 70 or t == 82 or t == 268 or t == 300) and not m.dead then F.hit(c.foe, m, DB.ref(c.foe.weapon.light_attack), {damage = 60, melee = true}) end
    if t == 272 then F.shot(c.foe, "@specials/arcane_bolt", nil, {x = m.pos.x + 1.5, y = 0, z = m.pos.z}, {x = -1, y = 0, z = 0}, {damage = 50}) end
    if t == 400 and not m.dead then F.hurt(m, 9000, c.foe, {true_damage = true}) end
    if t == 440 then c.log.rose = not m.dead return true end
    return false
end

local function of(t) return t and by_place[t.place] end
F.on("hit", function(h) local c = of(h.target) if c and c.me and h.src == c.me then c.log.hits += 1 c.log.damage += h.damage c.log.span += h.poise end end)
F.on("hit", function(h) local c = of(h.target) if c and h.target == c.me then c.log.taken = (c.log.taken or 0) + h.damage end end)
F.on("block", function(h) local c = of(h.target) if c and h.target == c.me then c.log.taken = (c.log.taken or 0) + 0.001 end end)
F.on("hurt", function(t, n, src) local c = of(t) if c and src == c.me then c.log.bites += n end end)
F.on("heal", function(t, n, src) local c = of(t) if c and src == c.me then c.log.heal += n c.log.heals += 1 end end)
F.on("buff", function(t, b, src) local c = of(t) if c and src and src.team == "kingdom" then c.log.span += t.buffs[b.id].left local k = t.name .. ":" .. b.id c.log.states[k] = (c.log.states[k] or 0) + 1 end end)
F.on("shot", function(s) local c = by_place[s.place] if c and s.owner == c.me then c.log.shots += 1 c.log.span += s.left + s.radius + s.damage end end)
F.on("mark", function(t, _, percent) local c = of(t) if c then c.log.span += percent c.log.marks += 1 end end)
F.on("taunt", function(t) local c = of(t) if c then c.log.taunts += 1 end end)
F.on("stun", function(t) local c = of(t) if c and t.team == "wild" then c.log.stuns += 1 end end)
F.on("wall", function(w) local c = by_place[w.place] if c then c.log.walls += 1 end end)
F.on("ko", function(t) local c = of(t) if c then c.log.kos += 1 end end)

if ONLY.trace then
    -- What happens to whom, blow by blow, for one Skill at a time.
    local function say(where, text) local c = where if c and c.t then game.log("TRACE " .. c.path .. "[" .. c.name .. "] " .. c.t .. " " .. text) end end
    local function states(t) local out = {} for id in t.buffs do table.insert(out, id) end if t.mark then table.insert(out, "mark") end return table.concat(out, "+") end
    F.on("start", function(f, act) local c = of(f) if c and f == c.me then say(c, "start " .. act.a.id .. " cd " .. tostring(f.cd[act.slot or ""])) end end)
    F.on("hit", function(h) say(of(h.target), h.src.name .. " hits " .. h.target.name .. " " .. h.a.id .. " " .. math.floor(h.damage) .. " (" .. states(h.target) .. ")") end)
    F.on("ko", function(t) say(of(t), t.name .. " falls, mana " .. math.floor(of(t) and of(t).me and of(t).me.mana or 0)) end)
    F.on("before_ko", function(t) local s = t.sk or {} say(of(t), "contract " .. tostring(s.contract and s.contract.mana) .. " thumb " .. tostring(s.thumb and s.thumb.mana)) return false end)
    F.on("hurt", function(t, n, src, o) say(of(t), (src and src.name or "?") .. " hurts " .. t.name .. " " .. math.floor(n) .. " " .. tostring(o and o.kind)) end)
    F.on("heal", function(t, n, src) say(of(t), (src and src.name or "?") .. " heals " .. t.name .. " " .. math.floor(n)) end)
end
local function line(c)
    local l, states = c.log, {}
    for k, n in l.states do table.insert(states, k .. "x" .. n) end
    table.sort(states)
    return (l.rose and "rose " or "") .. (l.friend and string.format("friend %d taken %d gift %d ", l.friend, l.taken or 0, l.most or 0) or "") .. string.format("dmg %d hits %d bites %d heal %d/%d shots %d stun %d mark %d taunt %d wall %d ko %d moved %d bar %d hp %d mana %d %s%s", l.damage, l.hits, l.bites, l.heal, l.heals, l.shots, l.stuns, l.marks, l.taunts, l.walls, l.kos, l.moved, l.barrier, l.hp, l.mana,
        table.concat(states, " "), (l.none and " NO ACTION" or "") .. (l.refused and " REFUSED " .. l.refused or ""))
end
local function report()
    table.sort(results, function(a, b) return a.path < b.path or a.path == b.path and a.name < b.name end)
    local plain, nothing, same = {}, {}, {}
    for _, c in results do if c.name == "plain" then plain[c.path] = line(c) .. c.log.where end end
    for _, c in results do
        local text, l = line(c), c.log
        game.log("CAST " .. c.class .. " " .. c.path .. " [" .. c.name .. "] " .. text)
        if l.none or l.refused or not c.gear and l.damage + l.bites + l.heal + l.marks + l.taunts + l.walls == 0 and next(l.states) == nil then table.insert(nothing, c.path .. "[" .. c.name .. "]") end
        if c.name ~= "plain" and c.name ~= "default" and text .. l.where == plain[c.path] then table.insert(same, c.path .. "[" .. c.name .. "]") end
    end
    game.log("NOTHING " .. #nothing .. ": " .. table.concat(nothing, " "))
    for i = 1, #same, 12 do game.log("SAME " .. #same .. ": " .. table.concat(same, " ", i, math.min(#same, i + 11))) end
    game.log(string.format("COST a tick %.2f ms, most %.2f ms, casts %d, memory %d KB", cost_sum / math.max(1, cost_n), cost_max, #results, gcinfo and gcinfo() or 0))
end

if ONLY.gear then add_gear() else add_cases() end
-- For a look at a baked Skill: show = {{path, capstone, "field", ...}}
if ONLY.show then
    for _, x in ONLY.show do
        local a, out = B.bake(B.live(x[1]), {x[2]}), {}
        for i = 3, #x do table.insert(out, x[i] .. "=" .. tostring(a[x[i]])) end
        game.log(x[1] .. "[" .. x[2] .. "] " .. table.concat(out, " "))
    end
end
function T.tick(dt)
    if T.done then return end
    local began = game.clock()
    F.tick(dt)
    Fx.tick(dt)
    local cost = game.clock() - began
    cost_max, cost_sum, cost_n = math.max(cost_max, cost), cost_sum + cost, cost_n + 1
    for i = #running, 1, -1 do
        local c = running[i]
        local ok, over = pcall(c.gear and gear_step or ONLY.close and close_step or step, c)
        if not ok then game.log("FAILED " .. c.path .. "[" .. c.name .. "]: " .. tostring(over)) end
        if not ok or over then table.remove(running, i) finish(c) end
    end
    local n = 0
    for i = 1, COLUMNS do
        if slot_free[i] and #cases > 0 and n < 2 then
            n += 1
            local c = table.remove(cases, 1)
            slot_free[i] = false
            local ok, err = pcall(begin, c, i)
            if ok then table.insert(running, c) else game.log("FAILED " .. c.path .. "[" .. c.name .. "]: " .. tostring(err)) slot_free[i] = true end
        end
    end
    if #cases == 0 and #running == 0 then T.done = true report() game.log("ALL DONE") end
end
return T
