-- world: none
-- The Training Room (training_room.ts): a hall to try a fighter, its own or a ready-made one, on a dummy or on any monster of the game,
-- with a readout of what the hits did. One hall: whoever comes shares it and its settings.
-- Pages: Training.page(p) -> {rows = {{key, label, value, text}}, readout}; Training.set(p, key, step) turns a row; Training.reset(p), Training.add(p).
local U = require("units")
local DB = require("db")
local K = require("training_kit")
local Training = {}
local PLACE = "training"
local CENTRE = {x = 0, z = 385}
local HALF = {x = 13, z = 9}
local MOST = 8
local RACES = {"human", "goblin", "skeleton", "orc", "troll", "demon", "dragonkin"}
local RACE_NAMES = {"Human", "Goblin", "Skeleton", "Orc", "Troll", "Demon", "Dragonkin"}
local UNITS = {{false, "Dummy"}, {"fighter", "Fighter"}, {"grunt", "Grunt"}, {"champion", "Champion"}, {"elite", "Elite"}, {"goblin_warlord", "Boss: Warlord"}, {"goblin_hexmaster", "Boss: Hexmaster"}, {"goblin_bomb_king", "Boss: Bomb King"},
    {"skeleton_bone_king", "Boss: Bone King"}, {"skeleton_lich", "Boss: Lich"}, {"skeleton_grave_knight", "Boss: Grave Knight"}, {"orc_warchief", "Boss: Warchief"}, {"orc_bonecaller", "Boss: Bonecaller"}, {"orc_siegebreaker", "Boss: Siegebreaker"},
    {"troll_mountain", "Boss: Mountain Troll"}, {"troll_bog", "Boss: Bog Troll"}, {"troll_frost", "Boss: Frost Troll"}, {"demon_forgelord", "Boss: Forgelord"}, {"demon_ashwitch", "Boss: Ashwitch"}, {"demon_pitwarden", "Boss: Pitwarden"},
    {"dragonkin_wyrm", "Boss: Elder Wyrm"}, {"dragonkin_ember", "Boss: Ember Wyrm"}, {"dragonkin_frost", "Boss: Frost Wyrm"}}
local BEHAVES = {"Standing", "Attacks every 2 s", "Full AI (Brigand)"}
local GAUGE = {"Empty", "Full", "Infinite"}
local INTERVAL = 120
local F, Foes, Go
local here, foes, read = {}, {}, {}
local n = 0
local set = {unit = 1, race = 1, fighter = 1, level = 1, behaves = 1, stamina = true, skills = true, gauge = 1}
local mine = {}                         -- player -> 0 its own character, 1.. a ready-made fighter

local function boss() local id = UNITS[set.unit][1] return id and string.find(id, "_") ~= nil end
local function race() return boss() and string.match(UNITS[set.unit][1], "^%a+") or RACES[set.race] end
local function spec_of(p)
    local i = mine[p] or 0
    local spec
    if i > 0 then
        spec = K.spec(K.preset(i), {team = "kingdom"})
        spec.class = K.class_of(i)
    else spec = K.mine(p) end
    return spec
end
local function options(f)
    f.tireless, f.free_skills, f.free_supers = set.stamina, set.skills, set.gauge == 3
    f.sg = set.gauge == 1 and 0 or f.max_sg or 300
end
local function sit(p, pos)
    local f = K.enter(p, PLACE, spec_of(p), pos or {x = CENTRE.x - 3, y = 0, z = CENTRE.z}, 0)
    if (mine[p] or 0) > 0 then K.dress(f, K.class_of(mine[p])) else K.dress(f, nil, K.call("sheet", "char", p)) end
    options(f)
    here[p] = f
    read[p] = {hits = 0, damage = 0, best = 0, last = 0, from = 0, till = 0}
end
-- One more opponent by the settings; `spot` counts them.
local function spawn(spot)
    local pos = {x = CENTRE.x + 2 + (spot % 4) * 2.2, y = 0, z = CENTRE.z + (spot // 4) * 3 - (spot % 2) * 1.2}
    local unit, f = UNITS[set.unit][1], nil
    if not unit then
        local spec = K.spec(DB.get("fighters/dummy"), {team = "wild", place = PLACE, level = set.level})
        f = K.spawn(spec, pos, math.pi, {kind = "dummy", race = "human", unit = "dummy"})
        f.modes.dummy = true
        if set.behaves == 3 then
            K.remove(f)
            f = K.spawn(K.spec(DB.get("fighters/brigand"), {team = "wild", place = PLACE, level = set.level}), pos, math.pi, {ai = "ai/brigand", race = "human", unit = "grunt"})
        end
    else
        local o = {race = race(), unit = unit, level = set.level, pos = pos, place = PLACE, loot = false, drops = false, yaw = math.pi}
        if unit == "fighter" then
            local list = Foes.roster(o.race)
            if #list == 0 then o.unit = "grunt" else o.fighter = list[(set.fighter - 1) % #list + 1] end
        end
        if boss() then
            o.arena = {pos = {x = CENTRE.x, y = 0, z = CENTRE.z}, radius = 9}
            f = Foes.boss(o)
        else f = Foes.spawn(o) end
        if f and set.behaves ~= 3 and not boss() then K.call("ai", "remove", f) end
    end
    if not f then return nil end
    f.training = {pos = pos, at = n + 45, spot = spot}
    table.insert(foes, f)
    return f
end
local function sweep()
    for _, f in foes do if F.of(f.id) == f then K.remove(f) end end
    foes = {}
    if Foes.clear then Foes.clear(PLACE) end
    for p in here do K.call("hud", "boss", p, nil) end
end
function Training.reset(p)
    if not here[p] then return "Come in first." end
    sweep()
    for q, f in here do
        if q == p or f.dead then sit(q) end
    end
    local f = spawn(0)
    if f and f.boss then for q in here do K.call("hud", "boss", q, f) end end
    return ""
end
function Training.add(p)
    if not here[p] then return "Come in first." end
    if boss() then return "One boss at a time." end
    local up = 0
    for _, f in foes do if not f.dead then up += 1 end end
    if up >= MOST then return "The hall is full." end
    spawn(#foes % MOST)
    return ""
end

-- ---- the settings
local function wrap(v, step, count) return (v - 1 + step) % count + 1 end
local TURN = {
    fighter_own = function(p, s) mine[p] = ((mine[p] or 0) + s) % (#K.PRESETS + 1) sit(p, here[p] and here[p].pos) return true end,
    unit = function(_, s) set.unit = wrap(set.unit, s, #UNITS) end,
    race = function(_, s) set.race = wrap(set.race, s, #RACES) end,
    fighter = function(_, s) set.fighter = wrap(set.fighter, s, 4) end,
    -- 1, 5, 10, 15 ... as in the original: one by one was sixty clicks.
    level = function(_, s) set.level = math.max(1, U.clamp(set.level // 5 + s, 0, 12) * 5) end,
    behaves = function(_, s) set.behaves = wrap(set.behaves, s, 3) end,
    stamina = function() set.stamina = not set.stamina return true end,
    skills = function() set.skills = not set.skills return true end,
    gauge = function(_, s) set.gauge = wrap(set.gauge, s, 3) return true end,
}
function Training.set(p, key, step)
    if not here[p] or not TURN[key] then return "Come in first." end
    local kept = TURN[key](p, step or 1)
    for _, f in here do options(f) end
    if not kept then Training.reset(p) end
    return ""
end
local function per_second(r) return r.till > r.from and r.damage / math.max((r.till - r.from) / 30, 1) or 0 end
function Training.page(p)
    local rows = {{key = "fighter_own", label = "Your fighter", text = (mine[p] or 0) == 0 and "Your own" or K.preset(mine[p]).display_name}, {key = "unit", label = "Opponent", text = UNITS[set.unit][2]}}
    local unit = UNITS[set.unit][1]
    if unit and not boss() then table.insert(rows, {key = "race", label = "Race", text = RACE_NAMES[set.race]}) end
    if unit == "fighter" then
        local list = K.part("foes").roster and K.part("foes").roster(RACES[set.race]) or {}
        table.insert(rows, {key = "fighter", label = "Which", text = #list > 0 and DB.get(list[(set.fighter - 1) % #list + 1]).display_name or "None of this race: a Grunt"})
    end
    table.insert(rows, {key = "level", label = "Level", text = tostring(set.level)})
    if not boss() then table.insert(rows, {key = "behaves", label = "Opponent does", text = BEHAVES[set.behaves]}) end
    table.insert(rows, {key = "stamina", label = "Infinite Stamina", text = set.stamina and "On" or "Off"})
    table.insert(rows, {key = "skills", label = "Infinite Specials", text = set.skills and "On" or "Off"})
    table.insert(rows, {key = "gauge", label = "Super gauge", text = GAUGE[set.gauge]})
    local r = read[p]
    return {rows = rows, readout = r and {last = r.last, best = r.best, hits = r.hits, damage = math.floor(r.damage + .5), per_second = math.floor(per_second(r) + .5)}}
end

-- ---- coming and going, each tick
function Training.enter(party)
    F, Foes = K.part("fight"), K.part("foes")
    local empty = next(here) == nil
    for i, p in party.members do
        sit(p, {x = CENTRE.x - 3, y = 0, z = CENTRE.z + (i - 1) * 1.6})
        K.hud(p, "mode_title", "Training Room")
        K.hud(p, "mode_hint", "X: settings   Esc: leave")
        K.call("sound", "music", p, "training")
    end
    if empty then
        K.field(PLACE, CENTRE, HALF)
        spawn(0)
    end
end
function Training.leave(p)
    if not here[p] then return end
    here[p], read[p] = nil, nil
    K.exit(p)
    if next(here) == nil then sweep() end
end
function Training.tick()
    K.watch()
    if next(here) == nil then return end
    n += 1
    for i = #foes, 1, -1 do
        local f = foes[i]
        local t = f.training
        if f.dead or f.gone then
            t.gone = t.gone or n + 60
            if n >= t.gone then
                table.remove(foes, i)
                if F.of(f.id) == f then K.remove(f) end
                -- A dummy gets up again; a monster is back for the next try.
                if #foes == 0 or f.modes and f.modes.dummy then spawn(t.spot) end
            end
        elseif set.behaves == 2 and not f.boss and n >= t.at then
            t.at = n + INTERVAL // 2
            local who = F.nearest and F.nearest(f, 400) or nil
            local d = who and {x = who.pos.x - f.pos.x, y = 0, z = who.pos.z - f.pos.z}
            F.press(f, "combo", d)
            F.release(f, "combo", d)
        end
    end
    if n % 30 == 0 then
        for p, f in here do
            if f.dead then sit(p) here[p].hp = here[p].max_hp end
            if set.gauge == 3 then here[p].sg = here[p].max_sg end
        end
    end
    for _, f in here do K.rope(f, CENTRE, HALF) end
    if n % 6 == 0 then
        for p in here do
            local r = read[p]
            K.hud(p, "mode_clock", r.last > 0 and "Last hit " .. r.last or nil)
            K.hud(p, "mode_right", r.hits > 0 and string.format("%d hit%s  %d damage", r.hits, r.hits == 1 and "" or "s", math.floor(r.damage + .5)) or nil)
            K.hud(p, "mode_order", r.hits > 1 and string.format("%d a second   best %d", per_second(r), r.best) or nil)
        end
    end
end
function Training.start()
    Go = require("go")
    Go.register("training", Training)
    F = K.part("fight")
    local UI = K.part("ui")
    if UI.menu then require("training_menus")(UI, K) end
    if not F.on then return end
    F.on("hit", function(h)
        local r = h.src and read[h.src.id]
        if not r or h.target == h.src or not h.target or h.target.place ~= PLACE then return end
        -- Two seconds of quiet begin a new count.
        if n - r.till > 60 then r.hits, r.damage, r.from = 0, 0, n end
        r.last = math.floor((h.damage or 0) + .5)
        r.hits, r.damage, r.till, r.best = r.hits + 1, r.damage + (h.damage or 0), n, math.max(r.best, r.last)
    end)
end
function Training.control(p, name, down)
    if name == "use" and down and here[p] and not K.call("ui", "is_open", p) then K.call("ui", "open", p, "training") end
end
function Training.foes() return foes end
return Training
