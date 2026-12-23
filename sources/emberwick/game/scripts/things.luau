-- Everything that stands on the island: lamps, chests, signs, braziers and doors, cracked
-- rock, updrafts, people, sounds. Built from places.luau, which the map makers wrote.
-- world: none
local U = require("util")
local Look = require("look")
local S = require("state")
local C = require("cast")
local F = require("foes")
local H = require("hero")
local Ice = require("ice")
local health = require("kit/health")
local kit = require("kit/core")
local PLACES = require("places")
local T = {by_kind = {}, things = {}, named = {}, on_talk = nil, on_lamp = nil, on_group = {}, on_crack = {}}
for _, q in PLACES do
    T.by_kind[q.kind] = T.by_kind[q.kind] or {}
    table.insert(T.by_kind[q.kind], q)
    T.named[q.name] = q
end
local function each(kind) return T.by_kind[kind] or {} end
local PIECE = {glimmers = "glimmers", heart = "a lamp heart: more health", oil = "lamp oil: the lantern holds more", page = "a page of Maren's log"}
T.PAGES = {
    "The light is not for the ships. I let them think so. It is for the thing that circles out past the reef, that comes when a window goes dark.",
    "Three flames, my teacher said: one for the water, one for the rock, one for the wind. They are not ours. We only keep them company.",
    "The apprentice sings to the lamp when he thinks I am asleep. It burns better for it. I have not told him.",
    "The bellringer walked into the lagoon the night Low Wick went under, still ringing. I hear him, some winters. I ring back.",
    "Old Cinder was a miner once, they say, who would not leave his fire. It is a poor thing to be warmed by and never warm.",
    "Moths do not hate the light. They love it. That is the trouble with them.",
    "I dreamed of him tonight, with his crown of eyes. He asked me for one flame. Only one. I said no, and woke with soot on my hands.",
    "If you are reading this, child, the lamp is out and I have gone up to argue. Bring a coat. Bring the flames. Do not be afraid of the dark, it is only waiting to be asked.",
}

-- ------------------------------------------------------------------ small lights to collect
local drops = {}      -- id -> {value, kind, at, till}
function T.drop(pos, count)
    for i = 1, count do
        local x, z = U.turned(game.random(360), U.rand(0.3, 1.2), 0)
        local id = game.spawn{kind = "glimmer", name = "glimmer", pos = {pos.x + x, pos.y + 0.7, pos.z + z}, model = "glimmer", hover = true, props = {value = 1}}
        drops[id] = {value = 1, at = U.now() + 0.5, till = U.now() + 60}
    end
    if game.random() < 0.22 then
        local id = game.spawn{kind = "heal", name = "warm light (heals)", pos = {pos.x, pos.y + 0.7, pos.z}, model = "heart", hover = true, scale = 0.6}
        drops[id] = {heal = 22, at = U.now() + 0.5, till = U.now() + 40}
    end
end
F.drop = T.drop
function T.gain(n, pos)
    S.glimmers += n
    S.save()
    H.refresh_all()
    if pos then game.sound("glimmer", pos, 0.6) end
end
local trails = {}
for _, q in each("glimmers") do
    for i, at in q.points or {q.pos} do table.insert(trails, {name = "g_" .. q.name .. i, pos = U.v(at)}) end
end
T.glimmer_count = #trails
game.every(0.12, function()
    local at = {}
    for _, p in game.players() do local e = game.entity(p) if e and not e.props.dead then at[p] = U.up(e.pos, 0.9) end end
    for id, d in drops do
        local e = game.entity(id)
        if not e then drops[id] = nil
        elseif U.now() > d.till then drops[id] = nil game.remove(id)
        elseif U.now() > d.at then
            for p, c in at do
                local far = U.dist(c, e.pos)
                if far < 1.0 then
                    drops[id] = nil
                    game.remove(id)
                    if d.heal then health.heal(p, d.heal) game.sound_to(p, "heart_up", 0.4) else T.gain(d.value, e.pos) end
                    break
                elseif far < 3.5 then
                    local k = math.min(1, 0.9 / far)
                    game.move(id, {e.pos.x + (c.x - e.pos.x) * k, e.pos.y + (c.y - e.pos.y) * k, e.pos.z + (c.z - e.pos.z) * k})
                end
            end
        end
    end
end)
local slow = 0
game.every(0.1, function()     -- the trails: only those near a player are in the world
    slow = slow % 5 + 1
    local at = {}
    for _, p in game.players() do local e = game.entity(p) if e then table.insert(at, U.up(e.pos, 0.9)) end end
    for i = slow, #trails, 5 do
        local t = trails[i]
        if not S.done[t.name] then
            local near, touch
            for _, c in at do
                local d = U.dist(c, t.pos)
                if d < 55 then near = true end
                if d < 1.7 then touch = true end
            end
            if touch then
                S.set(t.name)
                T.gain(1, t.pos)
                game.effect("glimmer_pop", t.pos)
                if t.id and game.entity(t.id) then game.remove(t.id) end
                t.id = nil
            elseif near and not t.id then t.id = game.spawn{kind = "glimmer", name = "glimmer", pos = t.pos, model = "glimmer", hover = true, props = {value = 1}}
            elseif not near and t.id then game.remove(t.id) t.id = nil end
        end
    end
end)

-- ------------------------------------------------------------------ lamps
local loops = {}      -- what can be heard near a place: {slot, at, l = {sound, volume}, r}
local function crackle(name, pos, volume, r)      -- a small fire
    for _, s in loops do if s.slot == name then return end end
    table.insert(loops, {slot = name, at = pos, l = {"fire", volume}, r = r})
end
local lamps = {}
local function glow(pos, y, r) game.fill({pos.x, pos.y + y, pos.z}, r, "lamp_glow") end
local function stand_lamp(q)
    local l = lamps[q.name]
    if l.id and game.entity(l.id) then game.remove(l.id) end
    local lit = S.lamps[q.name]
    l.id = game.spawn{kind = lit and "lamp_lit" or "lamp", name = q.name, pos = q.pos, yaw = q.yaw or 0, model = lit and "lamp_post_lit" or "lamp_post", script = "thing", size = {0.5, 2.6, 0.5}, props = {what = lit and "a burning lamp: rest here" or "a dark lamp: light it"}}
    if lit then U.shine(q.name, {l.pos.x, l.pos.y + T.LAMP_AT[2] - 0.1, l.pos.z}, 13, {color = "#ffb765", strength = 1.5, flicker = 0.15}) end
    if lit then crackle("lamp_" .. q.name, U.up(l.pos, 2), 0.14, 7) end
    if lit and not l.glow then l.glow = true local x, z = U.turned(q.yaw or 0, T.LAMP_AT[1], 0) glow({x = l.pos.x + x, y = l.pos.y, z = l.pos.z + z}, T.LAMP_AT[2], 0.16) end
end
T.LAMP_AT = {0, 2.12}
function T.near_lamp(pos, r)
    for name, l in lamps do if S.lamps[name] and U.dist(l.pos, pos) < (r or 6) then return name end end
end
H.lit = function(pos) return T.near_lamp(pos, 6) ~= nil end
local function rest(p, q)
    local e = game.entity(p)
    S.lamps[q.name] = true
    game.set_prop(p, "checkpoint", e.pos)
    game.set_prop(p, "checkpoint_yaw", e.yaw)
    game.set_data(p, "spot", string.format("%.2f %.2f %.2f %.0f", e.pos.x, e.pos.y, e.pos.z, e.yaw))
    health.heal(p, 999)
    H.list[p].fuel = H.max_fuel()
    if S.bun_max > 0 then S.buns = S.bun_max end
    S.save()
    H.refresh_all()
end
function T.light_lamp(p, q)
    local first = not S.lamps[q.name]
    local e = game.entity(p)
    U.face(p, U.v(q.pos))
    if first then
        U.act(p, C.hero.light.clip, C.hero.light.len)
        U.slow(p, "light", {speed = 0, jump = 0}, 0.9)
        game.after(C.hero.light.hit, function()
            if not game.entity(p) then return end
            rest(p, q)
            stand_lamp(q)
            game.sound("lamp_light", U.v(q.pos), 1)
            game.effect("lamp_burst", U.up(U.v(q.pos), T.LAMP_AT[2]))
            game.ring(q.pos, 0.5, {to_radius = 7, seconds = 1.2, color = U.COLOR.gold})
            local lit, all = 0, 0
            for name in lamps do all += 1 if S.lamps[name] then lit += 1 end end
            U.say(nil, "lamps", lit .. " / " .. all)
            U.banner("Lamp lit", "The dark will bring you back here. " .. lit .. " of " .. all .. " lamps burn.", 4)
            if T.on_lamp then T.on_lamp(q, lit, all) end
        end)
    else
        rest(p, q)
        game.sound_to(p, "checkpoint", 0.7)
        U.note(p, S.bun_max > 0 and "Rested. Health, lantern and buns are full." or "Rested. Health and lantern are full.", 3)
    end
end
function T.lamp_count()
    local lit, all = 0, 0
    for name in lamps do all += 1 if S.lamps[name] then lit += 1 end end
    return lit, all
end

-- ------------------------------------------------------------------ braziers and the doors they open
local braziers, doors = {}, {}
local function stand_brazier(b)
    if b.id and game.entity(b.id) then game.remove(b.id) end
    local lit = S.done["b_" .. b.q.name]
    b.id = game.spawn{kind = lit and "brazier_lit" or "brazier", name = b.q.name, pos = b.q.pos, model = lit and "brazier_lit" or "brazier", props = {what = lit and "burning" or "cold: needs a bolt of fire"}}
    if lit then U.shine(b.q.name, U.up(U.v(b.q.pos), 1.3), 10, {color = "#ff9a4a", strength = 1.4, flicker = 0.4}) end
    if lit then crackle("brazier_" .. b.q.name, U.up(U.v(b.q.pos), 1), 0.28, 10) end
    if lit and not b.glow then b.glow = true glow(U.v(b.q.pos), 0.95, 0.2) end
    H.targets[b.q.name] = not lit and U.up(U.v(b.q.pos), 0.9) or nil
end
local function open_door(d, quick)
    d.open = true
    local from = U.v(d.q.pos)
    local tall = d.size[2]
    if quick then for _, id in d.ids do if game.entity(id) then game.remove(id) end end return end
    game.sound("door_open", from, 1)
    for _, id in d.ids do U.slide(id, U.up(from, tall), 2.25, {done = function() game.remove(id) end}) end
end
function T.open_group(group, quick)
    S.set("d_" .. group)
    for _, d in doors do if d.q.group == group and not d.open then open_door(d, quick) end end
end
local function light_brazier(b)
    S.set("b_" .. b.q.name)
    stand_brazier(b)
    game.sound("brazier_light", U.v(b.q.pos), 1)
    game.effect("lamp_burst", U.up(U.v(b.q.pos), 1))
    local lit, all = 0, 0
    for _, o in braziers do if o.q.group == b.q.group then all += 1 if S.done["b_" .. o.q.name] then lit += 1 end end end
    U.note(nil, lit < all and ("A brazier catches. " .. lit .. " of " .. all .. ".") or "All of them burn. Something heavy moves.", 3)
    if lit == all and b.q.group then
        S.set("d_" .. b.q.group)      -- at once: the game may be closed before the door moves
        game.after(0.7, function() T.open_group(b.q.group) if T.on_group[b.q.group] then T.on_group[b.q.group]() end end)
    end
end
T.fires = {}     -- other things a flame can light: fn(pos, r, by)
H.on_fire = function(pos, r, by)
    for _, b in braziers do
        if not S.done["b_" .. b.q.name] and U.dist(U.up(U.v(b.q.pos), 0.7), pos) < r then light_brazier(b) end
    end
    for _, fn in T.fires do fn(pos, r, by) end
end

-- ------------------------------------------------------------------ cracked rock
local cracks = {}
local function empty(q)
    local a, b = U.v(q.pos), q.size
    game.box({a.x - b[1] / 2, a.y - b[2] / 2, a.z - b[3] / 2}, {a.x + b[1] / 2, a.y + b[2] / 2, a.z + b[3] / 2}, nil)
end
function T.box_distance(q, pos)
    local d = 0
    for i, k in {"x", "y", "z"} do d += math.max(0, math.abs(pos[k] - q.pos[i]) - q.size[i] / 2) ^ 2 end
    return math.sqrt(d)
end
H.on_boom = function(pos, by)
    local n = 0
    for _, q in cracks do
        if not S.done["c_" .. q.name] and T.box_distance(q, pos) < 2.3 then
            S.set("c_" .. q.name)
            empty(q)
            n += 1
            for i = -1, 1 do game.effect("rock_burst", {q.pos[1] + i * q.size[1] * 0.25, q.pos[2] + i * 0.4, q.pos[3] + i * q.size[3] * 0.25}) end
            if T.on_crack[q.name] then T.on_crack[q.name](by) end
        end
    end
    if n > 0 then game.sound("rock_break", pos, 1) end
end

-- ------------------------------------------------------------------ chests, signs, people
local function open_chest(p, q, id)
    if S.done["o_" .. q.name] then return end
    S.set("o_" .. q.name)
    game.sound("chest_open", U.v(q.pos), 1)
    game.remove(id)
    game.spawn{kind = "chest_open", name = q.name, pos = q.pos, yaw = q.yaw or 0, model = "chest_open"}
    local at = U.up(U.v(q.pos), 0.8)
    game.effect("lamp_burst", at)
    if q.item == "heart" then
        S.hearts += 1 S.save() H.set_max()
        game.sound("heart_up", at, 1)
        U.banner("Lamp heart", "You can take more now: " .. H.max_hp() .. " health.", 4)
    elseif q.item == "oil" then
        S.oil += 1 S.save()
        game.sound("heart_up", at, 1)
        U.banner("Lamp oil", "The lantern holds more flame.", 4)
    elseif q.item == "page" then
        S.pages += 1 S.save()
        game.sound("page_found", at, 1)
        U.say(p, "page", T.PAGES[(S.pages - 1) % #T.PAGES + 1], 14)
        U.say(p, "page_title", "Maren's log, page " .. S.pages .. " of " .. T.page_count, 14)
        game.set_data(p, "s_pages", S.pages)
    else
        local n = q.amount or 20
        T.gain(n, at)
        U.note(p, "+" .. n .. " glimmers", 3)
    end
end
local pages = 0
for _, q in each("chest") do if q.item == "page" then pages += 1 end end
T.page_count = pages

-- the script "thing" sends every E press here
local uses = {}
function T.use(id, p)
    if S.busy then return end
    local fn = uses[id]
    if fn then fn(p) return end
    local e = game.entity(id)
    if not e then return end
    if (e.kind == "lamp" or e.kind == "lamp_lit") and T.named[e.name] then T.light_lamp(p, T.named[e.name]) end
end
function T.usable(id, fn) uses[id] = fn end
local HINT = {lamp = "Light the lamp", lamp_lit = "Rest at the lamp", chest = "Open", sign = "Read", npc = "Talk", flame = "Take the flame", gate = "Place the flames", great_lamp = "Light the great lamp", cat = "Pick up Soot"}
local people = {}
T.people = people
function T.idle(n)       -- back to what they do all day
    n.since = n.c.work and U.now()
    game.play(n.id, n.c.idle)
end
Look.changed = function() for _, n in people do if n.since then T.idle(n) end end end      -- the hammer and its sound start again together
function T.person(q)
    local c = C.people[q.who]
    local id = game.spawn{kind = q.who == "soot" and "cat" or "npc", name = c.name, pos = q.pos, yaw = q.yaw or 0, rig = Look.rig(c.rig), script = "thing"}
    people[q.who] = {id = id, q = q, c = c, yaw = q.yaw or 0}
    T.idle(people[q.who])
    uses[id] = function(p) if T.on_talk then T.on_talk(p, q.who, id) end end
    return id
end
function T.talking(who, on)
    local n = people[who]
    if not n or not game.entity(n.id) then return end
    n.talks, n.since = on, nil
    if on then if n.c.idle ~= "sit" then U.act(n.id, "talk") end return end
    if n.c.work then game.play(n.id, nil) else T.idle(n) end
    game.after(n.c.work and 0.4 or 1.5, function()       -- and turned back to where they were
        if n.talks or not game.entity(n.id) then return end
        U.turn(n.id, n.yaw, n.c.work and function() if not n.talks then T.idle(n) end end)
    end)
end
-- work that can be heard: Hob's hammer rings when it is seen to land
game.on("tick", function(dt)
    for _, n in people do
        if n.since then
            local w, t = n.c.work, U.now() - n.since - U.SEEN
            for _, hit in w.hits do
                local past = (t - hit[1]) % w.len
                if t > 0 and past < dt - 1e-4 and U.nearest(U.v(n.q.pos), 30) then
                    local at = U.front(game.entity(n.id), w.ahead, 0, w.up)
                    game.sound(w.sound, at, 0.8 * hit[2])
                    if hit[2] > 0.6 then game.effect(w.spark, at) end
                end
            end
        end
    end
end)
-- Pip waves at whoever comes by; Soot purrs for whoever sits near
game.every(0.5, function()
    if S.busy or not S.started then return end
    local n = people.pip
    local e = n and not n.talks and game.entity(n.id)
    local p, far = nil, nil
    if e then p, far = U.nearest(e.pos, 9) end
    if p and far > 2.5 and U.now() > (n.wave_at or 0) then
        U.turn(n.id, U.yaw_to(e.pos, game.entity(p).pos), function() if not n.talks then U.act(n.id, "wave", 1.0) end end)
        game.after(3.5, function() if not n.talks and game.entity(n.id) then U.turn(n.id, n.yaw) end end)
    end
    if p then n.wave_at = U.now() + 40 end
    local cat = people.soot and game.entity(people.soot.id)
    if cat and U.nearest(cat.pos, 3.2) and U.now() > (people.soot.purr_at or 0) then
        people.soot.purr_at = U.now() + U.rand(7, 13)
        game.sound("cat_purr", cat.pos, 0.35)
    end
end)

-- ------------------------------------------------------------------ groups of creatures
local groups = {}
local function group_of(q)
    local list = {}
    local what = q.what
    if type(what) == "table" then
        for i, w in what do table.insert(list, {w, U.v(q.spots and q.spots[i] or q.pos)}) end
    else
        local n = q.count or 1
        for i = 1, n do
            local at = q.points and q.points[i] and U.v(q.points[i]) or U.v(q.pos)
            if not q.points and n > 1 then
                local x, z = U.turned(i * 360 / n, math.min(q.radius or 1.4, 1.8), 0)
                at = {x = at.x + x, y = at.y, z = at.z + z}
            end
            table.insert(list, {what, at})
        end
    end
    return list
end
for _, q in each("enemy") do
    local g = q.group and ("t_" .. q.group) or q.name
    if type(q.what) == "table" then g = q.name end
    groups[g] = groups[g] or {name = g, list = {}, yaw = q.yaw}
    for _, one in group_of(q) do table.insert(groups[g].list, one) end
end
T.groups = groups
game.every(0.5, function()
    if S.busy or not S.started then return end
    for name, g in groups do
        if not S.done["e_" .. name] then
            local at = g.list[1][2]
            local near, far = false, true
            for _, p in game.players() do
                local e = game.entity(p)
                if e then
                    local d, up = U.flat(e.pos, at), math.abs(e.pos.y - at.y)
                    if d < 26 and up < 7 then near = true end
                    if d < 62 and up < 24 then far = false end
                end
            end
            if near and not g.on then
                g.on = true
                F.on_dead[name] = function() S.set("e_" .. name) end
                for _, one in g.list do F.make(one[1], one[2], g.yaw, {group = name}) end
                return
            elseif far and g.on then g.on = nil F.on_dead[name] = nil F.clear(name) end
        end
    end
end)
function T.reset_groups() for name, g in groups do if g.on and not S.done["e_" .. name] then g.on = nil F.on_dead[name] = nil F.clear(name) end end end

-- ------------------------------------------------------------------ falling, sounds, hints
local LOOPS = {water = {"sea", 0.5}, sea = {"sea", 0.6}, wind = {"wind", 0.5}, fire = {"fire", 0.6}, drips = {"drips", 0.7}, creak = {"tower_creak", 0.5}, tower_creak = {"tower_creak", 0.6}}
for i, q in each("sound") do if LOOPS[q.what] then table.insert(loops, {slot = "air" .. i, at = U.v(q.pos), l = LOOPS[q.what], r = (q.radius or 15) + 12}) end end
game.every(1, function()      -- only the ones somebody can hear
    for _, s in loops do
        local near = U.nearest(s.at, s.on and s.r + 6 or s.r) ~= nil
        if near ~= (s.on == true) then
            s.on = near
            if near then game.loop(s.slot, s.l[1], {at = s.at, volume = s.l[2], fade = 1.5}) else game.loop(s.slot, nil, {fade = 1.5}) end
        end
    end
end)
game.every(0.2, function()
    for _, p in game.players() do
        local e = game.entity(p)
        if e and H.list[p] then
            -- where the feet were a moment ago: a long fall passes a thin layer between two looks
            local h = H.list[p]
            local was = h.was and h.was.y - e.pos.y < 9 and U.flat(h.was, e.pos) < 6 and h.was.y or e.pos.y
            h.was = e.pos
            for _, q in each("fall_back") do
                local d = q.size
                if math.abs(e.pos.x - q.pos[1]) < d[1] / 2 and e.pos.y < q.pos[2] + d[2] / 2 and math.max(e.pos.y, was) > q.pos[2] - d[2] / 2 and math.abs(e.pos.z - q.pos[3]) < d[3] / 2 then
                    H.list[p].gliding = nil
                    game.set_motion(p, nil)
                    game.move(p, U.up(U.v(q.to), 0.1))
                    game.damage(p, 8)
                    game.sound("dodge", U.v(q.to), 0.8)
                    U.note(p, "A warm hand catches your collar.", 2.5)
                    break
                end
            end
            -- what E would do here
            local best, bd
            for _, id in game.near(U.up(e.pos, 0.8), 3) do
                local o = id ~= p and game.entity(id)
                if o and o.script == "thing" and (o.kind ~= "lamp_lit" or true) then
                    local d = U.dist(o.pos, e.pos)
                    if not bd or d < bd then best, bd = o, d end
                end
            end
            game.ui_set(p, "prompt", best and not S.busy and ("E   " .. (HINT[best.kind] or "Use") .. (best.kind == "npc" and " to " .. best.name or "")) or nil)
        end
    end
end)

-- ------------------------------------------------------------------ everything in its place
local function all_lit(group)
    local any = false
    for _, b in braziers do
        if group and b.q.group == group then any = true if not S.done["b_" .. b.q.name] then return false end end
    end
    return any
end
function T.build()
    for _, q in each("lamp") do lamps[q.name] = {pos = U.v(q.pos), q = q} stand_lamp(q) end
    for _, q in each("chest") do
        if S.done["o_" .. q.name] then game.spawn{kind = "chest_open", name = q.name, pos = q.pos, yaw = q.yaw or 0, model = "chest_open"}
        else
            local id = game.spawn{kind = "chest", name = q.name, pos = q.pos, yaw = q.yaw or 0, model = "chest", script = "thing"}
            uses[id] = function(p) open_chest(p, q, id) end
        end
    end
    for _, q in each("sign") do
        local id = game.spawn{kind = "sign", name = q.name, pos = q.pos, yaw = q.yaw or 0, model = "signpost", script = "thing", props = {text = q.text}}
        uses[id] = function(p) U.say(p, "page", q.text, 7) U.say(p, "page_title", "A sign", 7) game.sound_to(p, "ui_ok", 0.5) end
    end
    for _, q in each("brazier") do local b = {q = q} table.insert(braziers, b) stand_brazier(b) end
    for _, q in each("door") do
        if q.group ~= "keepers_gate" then
            local w, h = q.size[1], q.size[2]
            local along_x = (q.yaw or 0) % 180 == 90
            local d = {q = q, size = {w, h}, ids = {}}
            table.insert(doors, d)
            if S.done["d_" .. (q.group or q.name)] or all_lit(q.group) then d.open = true
            else
                d.ids[1] = game.spawn{kind = "platform", name = q.name, pos = q.pos, size = along_x and {w + 0.3, h + 0.2, 0.4} or {0.4, h + 0.2, w + 0.3}}
                d.ids[2] = game.spawn{kind = "door", name = q.name .. " (shut)", pos = q.pos, yaw = along_x and 90 or 0, model = "door_oak", scale = math.max(w / 2.0, h / 3.0)}
            end
        end
    end
    for _, q in each("crack") do table.insert(cracks, q) if S.done["c_" .. q.name] then empty(q) end end
    for _, q in each("updraft") do table.insert(H.updrafts, {pos = U.v(q.pos), radius = q.radius, top = q.top}) end
    for _, q in each("npc") do if q.who ~= "maren" and not (q.who == "soot" and S.done.q_cat_found) then T.person(q) end end
end
game.every(0.45, function()      -- the updrafts can be seen
    for _, u in H.updrafts do
        if U.nearest(u.pos, 45) then
            local x, z = U.turned(game.random(360), U.rand(0, u.radius * 0.8), 0)
            game.effect("updraft", {u.pos.x + x, u.pos.y + 0.3 + (game.random() ^ 2) * math.min(16, u.top - u.pos.y), u.pos.z + z}, {x = 0, y = 1, z = 0})
        end
    end
end)
function T.hint(kind, text) HINT[kind] = text end
return T
