-- world: none
-- The Tutorial (tutorial_runner.gd, tutorial_mode.ts): seventeen lessons with a ready-made fighter. A lesson builds its two fighters, presses
-- the opponent's buttons on its timer and watches the fight to tell when a step's goal is met; every step has a demo ("Show me").
-- Go.to(p, "tutorial", {lesson = n}); Tutorial.page(p), Tutorial.show(p), Tutorial.skip(p). Three halls, one player each; more wait.
local U = require("units")
local DB = require("db")
local K = require("training_kit")
local Auto = require("survivor_auto")
local Tutorial = {speed = 1}
local COURSE = DB.get("tutorial/course")
Tutorial.LEVELS = {"First fight", "More moves", "Advanced"}
local BLURBS = {"You can move, attack, dodge a painted attack, cast and block. In a party, everyone plays one of three roles:",
    "The Combo chain, Stamina, your first Specials, casting and projectiles. The Specials here belong to a ready-made fighter: in the real game you earn your own as your character levels up.",
    "Supers, poise, status effects, Barrier and a final fight."}
local ROLES = {"Damage: hit hard and fast.", "Tank: hold the monsters with a shield.", "Healer: keep your friends on their feet."}
local NEXT = {"Next: the courtyard. The Helper there teaches more whenever you want.", "Next: Advanced. In the Training Room you can try ready-made fighters.", "You've learned the basics. Next: the castle, or duel a friend at the Duel Pit."}
local HALLS = {{x = 0, z = 415}, {x = -27, z = 415}, {x = 27, z = 415}}
local HALF = {x = 11.2, z = 8.2}
local KEYS = {move = "WASD", normal = "J (left mouse)", light = "J (left mouse)", medium = "J (left mouse)", unique = "K (right mouse)", heavy = "K (right mouse)", parry = "K (right mouse)", block = "K (right mouse)", dodge = "Space", special_1 = "Q", special_2 = "E", special_3 = "F", super = "R", use = "X", interact = "X", map = "M", character = "C"}
local GOAL = {REACH = 0, HIT = 1, PARRY = 2, EVADE = 4, START = 5, STATUS = 6, KO = 7, NO_DODGE = 8, DODGE_FULL = 9, READY = 10, HURT = 11, INTERRUPT = 12, MANA = 13}
local DIR = {E = {1, 0}, SE = {1, 1}, S = {0, 1}, SW = {-1, 1}, W = {-1, 0}, NW = {-1, -1}, N = {0, -1}, NE = {1, -1}}
local BUTTON = {normal = "combo", light = "combo", medium = "combo", unique = "unique", heavy = "unique", parry = "unique", dodge = "dodge", dash = "dodge", sp1 = "special1", sp2 = "special2", sp3 = "special3", super = "super",
    special_1 = "special1", special_2 = "special2", special_3 = "special3"}
local MARKER, STREAK, STUCK, TAIL = 30, 60, 1200, 150
local F, Go
local runs = {}                         -- player -> run
local done = {}                         -- player -> {[lesson id] = true}

local lessons = {}
for i, r in COURSE.lessons do lessons[i] = DB.ref(r) end
local function id_of(i) return string.match(COURSE.lessons[i], "[^/]+$") end
-- What the lessons say about a gamepad, said for mouse and keys.
local SWAPS = {{" (the left trigger on a pad)", ""}, {"point the stick", "point with the mouse"}, {"You wear Archmage robes, so you have a Barrier (the blue bar). Stand in front of the dummy and let its attack land: watch the Barrier take the hit instead of your Health. Take a hit.", "Stand by the dummy and take a hit: the Barrier, the thin bar under your Health, takes it."},
    {"3 times in a row as", "3 times quickly, one right after the other, as"}, {", until its bar is full.", ", and watch its poise bar fill."}}
local function words(t)
    t = string.gsub(t or "", "{([%w_]+)}", function(k) return KEYS[k] or k end)
    for _, s in SWAPS do t = table.concat(string.split(t, s[1]), s[2]) end
    return t
end
local function lesson_done(p, i) return done[p] ~= nil and done[p][id_of(i)] == true end
local function at(r, pos) return {x = r.hall.x + (pos.x or 0) / 40, y = 0, z = r.hall.z + (pos.y or 0) / 40} end
local function step(r) return r.lesson.steps[r.step] end

-- ---- roles: what the goals ask for by name
local function build_roles(r)
    local roles = {}
    local function add(a, list)
        a = DB.ref(a)
        while a do
            local have = roles[a.id] or {}
            for _, x in list do have[x] = true end
            roles[a.id] = have
            a = DB.ref(a.next_action)
        end
    end
    local f = r.me
    for _, w in {f.weapon, DB.get("weapons/fists/fists")} do
        add(w.light_attack, {"light"}) add(w.medium_attack, {"medium"}) add(w.heavy_attack, {"heavy"}) add(w.unique, {"heavy"}) add(w.defense, {"block"})
    end
    add(f.unique, {"heavy"})
    add(r.spec.dodge, {"dodge"})
    for i, a in r.spec.specials or {} do add(a, {"special", "special_" .. i}) end
    for _, a in r.spec.supers or {} do add(a, {"super"}) end
    r.roles = roles
end
local function matches(have, wanted)
    if not wanted or #wanted == 0 then return true end
    for _, w in wanted do if have and have[w] then return true end end
    return false
end

-- ---- a step
local function mark(r)
    if r.ring then game.remove(r.ring) r.ring = nil end
    local s = step(r)
    local m = s and s.goal == GOAL.REACH and s.markers and s.markers[r.progress + 1]
    if m then
        r.mark = at(r, m)
        r.ring = game.spawn{kind = "marker", pos = {x = r.mark.x, y = .05, z = r.mark.z}, model = "md_marker"}
        K.call("ui", "guide", r.p, r.mark, "Walk here")
    else r.mark = nil K.call("ui", "guide", r.p, nil) end
end
local function needed(s) return s.goal == GOAL.REACH and #(s.markers or {}) or math.max(1, s.count) end
local function tell(r)
    local s = step(r)
    if not s then return end
    local n = needed(s)
    K.hud(r.p, "mode_title", string.format("Lesson %d: %s", r.index, r.lesson.title))
    K.hud(r.p, "mode_clock", string.format("Step %d of %d", r.step, #r.lesson.steps))
    K.hud(r.p, "mode_right", n > 1 and string.format("%d of %d", math.min(r.progress, n), n) or nil)
    K.hud(r.p, "mode_order", r.demo and "Watch..." or "X: show me")
    K.hud(r.p, "mode_hint", words(s.instruction))
end
local function share(s, l, key) local v = s and s[key] or -1 return v >= 0 and v or l[key] end
-- Both fighters stand where the lesson starts, with what the step gives them.
local function stand(r)
    local l, s = r.lesson, step(r)
    local spec = K.spec(DB.ref(l.player), {team = "kingdom"})
    if l.specials then spec.specials = DB.refs(l.specials) end
    spec.dodge = spec.dodge or DB.get("actions/dodge")
    spec.super_gauge, spec.sheet = true, nil
    r.spec = spec
    r.me = K.enter(r.p, r.place, spec, at(r, l.player_pos), l.player_facing * math.pi / 4)
    local f = r.me
    f.tireless, f.free_skills, f.free_supers = l.infinite_dodges, l.infinite_specials, l.super_gauge == 2
    f.mana = f.max_mana * share(s, l, "start_mana_percent") / 100
    f.sg = l.super_gauge > 0 and (f.max_sg or 300) or 0
    if s and s.start_dodge_charges >= 0 then f.stamina = math.min(f.max_stamina, s.start_dodge_charges * F.stamina_cost(f, DB.ref(spec.dodge))) end
    if r.class ~= spec.weapon.id then
        r.class = spec.weapon.id
        K.call("look", "weapon", f.body, spec.weapon)
    end
    if r.foe then K.remove(r.foe) r.foe = nil end
    if l.opponent then
        local res = DB.ref(l.opponent)
        local o = K.spec(res, {team = "wild", place = r.place, rank = l.opponent_rank, base_health = res.ai and res.max_health * 6 or nil})     -- the last test's Brigand fell to two hits
        r.foe = K.spawn(o, at(r, l.opponent_pos), l.opponent_facing * math.pi / 4, {kind = "dummy", race = "human", unit = res.ai and "champion" or "dummy", ai = res.ai and string.sub(res.ai, 2) or nil})
        if not res.ai then r.foe.tireless, r.foe.free_skills = true, true end
        r.foe_ai = res.ai ~= nil
    end
    build_roles(r)
    r.t, r.streak, r.streak_at, r.from = 0, 0, -1000, {}
    r.was = nil
end
local function begin_step(r)
    r.progress, r.idle = 0, 0
    r.auto_shown = nil
    mark(r)
    tell(r)
end

-- ---- demos
local function parse(lines)
    local list, last = {}, 0
    for _, line in lines or {} do
        local span, rest = string.match(line, "^(%S+)%s*(.*)$")
        local a, b = string.match(span, "^(%d+)%-(%d+)$")
        a, b = tonumber(a or span), tonumber(b or span)
        local e = {from = a, to = b}
        for token in string.gmatch(rest, "%S+") do
            if DIR[token] then local d = DIR[token] local n = math.sqrt(d[1] * d[1] + d[2] * d[2]) e.dir = {x = d[1] / n, y = 0, z = d[2] / n}
            elseif token == "block" then e.button, e.hold = "unique", true
            else e.button = BUTTON[token] end
        end
        last = math.max(last, b)
        table.insert(list, e)
    end
    return {list = list, last = last}
end
local function play_demo(r, d)
    local f = r.me
    local walk
    for _, e in d.list do
        if e.button and not e.pressed and r.t >= e.from then
            e.pressed = true
            local dir = e.dir
            if not dir and r.foe then dir = {x = r.foe.pos.x - f.pos.x, y = 0, z = r.foe.pos.z - f.pos.z} end
            F.press(f, e.button, dir)
            if not e.hold then F.release(f, e.button, dir) end
        end
        if e.hold and e.pressed and not e.let and r.t > e.to then e.let = true F.release(f, e.button) end
        if e.dir and not e.button and r.t >= e.from and r.t <= e.to then walk = e.dir end
    end
    -- A player's legs belong to the engine: the demo pushes them along at walking pace.
    if walk and (not f.act or F.casting(f)) then
        local v = F.speed_of(f) / 40 * (f.act and .5 or 1)
        f.push_on = {x = walk.x * v, z = walk.z * v, left = 2}
        f.yaw = math.atan2(walk.z, walk.x)
    end
end
local function advance(r)
    r.step += 1
    if step(r) then
        K.banner(r.p, "Nice!", "good", 1.2)
        K.cue("jingle_quest_step", r.p)
        r.state, r.at = "between", r.clock + 1
    else
        r.state = "done"
        local p, i = r.p, r.index
        done[p] = done[p] or {}
        local first = not done[p][id_of(i)]
        done[p][id_of(i)] = true
        K.call("store", "save", p, "tutorial", done[p])
        if first then K.call("quests", "bump", p, "lessons_done", 1, id_of(i)) end
        K.cue("jingle_victory", p)
        K.hud(p, "mode_hint", nil)
        local l = r.lesson
        local lines = {l.title .. ": done."}
        local all, last = true, true
        for j, o in lessons do
            if o.level == l.level then
                if not lesson_done(p, j) then all = false end
                if j > i then last = false end
            end
        end
        if last and all then
            lines = {Tutorial.LEVELS[l.level + 1] .. " complete! " .. BLURBS[l.level + 1]}
            if l.level == 0 then for _, x in ROLES do table.insert(lines, x) end end
            table.insert(lines, NEXT[l.level + 1])
        end
        local buttons = {{id = "again", text = "Replay"}, {id = "leave", text = "Leave"}}
        if lessons[i + 1] then table.insert(buttons, 1, {id = "next", text = "Next: " .. lessons[i + 1].title}) end
        game.after(1.2, function()
            if runs[p] ~= r or r.state ~= "done" then return end
            K.result(p, {title = "Lesson complete!", won = true, lines = lines, buttons = buttons}, function(id)
                if id == "leave" then Go.home(p, "tutorial") else Tutorial.play(p, id == "next" and i + 1 or i) end
            end)
        end)
    end
end
-- The card before a step: what it is about, Start or Show me.
local function card(r)
    local s = step(r)
    stand(r)
    begin_step(r)
    K.lock(r.p, true)
    r.state = "card"
    local text = words(s.intro ~= "" and s.intro .. "\n\n" .. s.instruction or s.instruction)
    K.call("ui", "ask", r.p, r.lesson.title, text, s.demo and {{text = "Start", main = true}, {text = "Show me"}} or {{text = "Start", main = true}}, function(i)
        if runs[r.p] ~= r or r.state ~= "card" then return end
        if i == 2 then Tutorial.show(r.p) else Tutorial.go(r.p) end
    end)
end
function Tutorial.go(p)
    local r = runs[p]
    if not r or r.state ~= "card" then return end
    r.state, r.demo, r.t = "play", nil, 0
    K.lock(p, false)
    tell(r)
end
function Tutorial.show(p)
    local r = runs[p]
    local s = r and step(r)
    if not s or not s.demo or r.state ~= "play" and r.state ~= "card" then return end
    stand(r)
    begin_step(r)
    r.auto_shown = true
    r.state, r.demo = "play", parse(s.demo)
    K.lock(p, true, true)
    K.say(p, "Watch...")
    tell(r)
end
function Tutorial.play(p, i)
    local r = runs[p]
    if not r or not lessons[i] then return end
    if r.ring then game.remove(r.ring) r.ring = nil end
    r.index, r.lesson, r.step = i, lessons[i], 1
    card(r)
end

-- ---- what counts
local function count(r, n)
    if r.state ~= "play" or n <= 0 then return end
    r.progress += n
    r.idle = 0
    if r.progress >= needed(step(r)) then r.met = true else tell(r) if r.mark then mark(r) end K.cue("ui_confirm", r.p) end
end
local function run_of(f) if not f then return nil end local r = runs[f.id] if r and r.me == f then return r end return nil end
local function run_with(f) for _, r in runs do if r.foe == f then return r end end return nil end
local function watch()
    F.on("hit", function(h)
        local r = run_of(h.src)
        if r and r.state == "play" and h.target == r.foe then
            local s = step(r)
            if s.goal ~= GOAL.HIT then return end
            if r.t - r.streak_at > STREAK then r.streak = 0 end
            r.streak += 1
            r.streak_at = r.t
            local id = h.a and h.a.id
            if matches(r.roles[id], s.roles) and matches(r.from[id], s.from_roles) and r.streak >= s.min_combo then count(r, 1) end
            return
        end
        r = run_of(h.target)
        if r and r.state == "play" then
            local s = step(r)
            if s.goal == GOAL.HURT and (not s.barrier or (h.barrier or 0) > 0) then count(r, 1) end
        end
    end)
    F.on("block", function(h)
        local r = run_of(h.target)
        if r and r.state == "play" and step(r).goal == GOAL.PARRY and (not step(r).projectile or h.shot) then count(r, 1) end
    end)
    F.on("evade", function(t)
        local r = run_of(t)
        if r and r.state == "play" and step(r).goal == GOAL.EVADE and matches(t.act and r.roles[t.act.a.id] or {}, step(r).roles) then count(r, 1) end
    end)
    F.on("buff", function(t, b)
        local r = run_with(t)
        local s = r and r.state == "play" and step(r)
        if s and s.goal == GOAL.STATUS and table.find(s.statuses or {}, b.id) then count(r, 1) end
    end)
    F.on("ko", function(t)
        local r = run_with(t)
        if r and r.state == "play" and step(r).goal == GOAL.KO then count(r, 1) end
    end)
    F.on("interrupted", function(t)
        local r = run_with(t)
        if r and r.state == "play" and step(r).goal == GOAL.INTERRUPT then count(r, 1) end
    end)
    F.on("start", function(f, act)
        local r = run_of(f)
        if not r or r.state ~= "play" then return end
        local from = r.was and r.t - r.was_at < 12 and (r.roles[r.was] or {}) or {free = true}
        local a = act.a
        while a do r.from[a.id] = from a = DB.ref(a.next_action) end
        r.was, r.was_at = act.a.id, r.t
        local s = step(r)
        if s.goal == GOAL.START and matches(r.roles[act.a.id], s.roles) and matches(from, s.from_roles) then
            if s.self_status == "" or f.buffs[s.self_status] then count(r, 1) end
        end
    end)
end
local function check(r)
    local s, f = step(r), r.me
    if s.goal == GOAL.REACH then if r.mark and K.near_flat(f.pos, r.mark, MARKER / 40 + .15) then count(r, 1) end
    elseif s.goal == GOAL.NO_DODGE then if f.stamina < (s.amount + 1) * F.stamina_cost(f, DB.ref(r.spec.dodge)) then count(r, 1) end
    elseif s.goal == GOAL.DODGE_FULL then if f.stamina >= f.max_stamina - .01 then count(r, 1) end
    elseif s.goal == GOAL.MANA then if f.mana >= s.amount then count(r, 1) end
    elseif s.goal == GOAL.READY then
        if not F.cooldown(f, "special1") then count(r, 1) end
    end
end

-- ---- each tick
function Tutorial.tick(dt)
    for _, r in runs do
        r.clock += dt * Tutorial.speed
        if r.state == "between" and r.clock >= r.at then card(r)
        elseif r.state == "card" and not K.call("ui", "is_open", r.p) then Tutorial.go(r.p)
        elseif r.state == "play" then
            local ticks = math.floor(dt * 60 + .5)
            r.t += ticks
            local f, o, s = r.me, r.foe, step(r)
            if f.act and r.was then r.was_at = r.t end
            if o and not r.foe_ai and r.lesson.opponent_action ~= "" and not o.dead then
                local l = r.lesson
                local k = r.t - l.opponent_first
                if k >= 0 and k // l.opponent_interval ~= (k - ticks) // l.opponent_interval or k >= 0 and k < ticks then
                    local d = {x = f.pos.x - o.pos.x, y = 0, z = f.pos.z - o.pos.z}
                    local b = BUTTON[l.opponent_action] or l.opponent_action
                    F.press(o, b, d)
                    F.release(o, b, d)
                end
            end
            if r.demo then play_demo(r, r.demo) end
            if s.auto_flags > 0 then Auto.play(f, F, {combo_only = s.auto_flags % 2 == 1 and s.auto_flags < 2}) end
            check(r)
            if r.met then
                r.met = nil
                if r.demo then r.demo.last = math.min(r.demo.last, r.t) r.demo.met = true r.progress = 0
                else advance(r) end
            end
            if r.demo and r.state == "play" and r.t > r.demo.last + TAIL then
                r.shown_met = r.demo.met or false
                r.demo = nil
                stand(r)
                begin_step(r)
                r.auto_shown = true
                K.lock(r.p, false)
                K.banner(r.p, "Your turn", "good", 1.2)
            elseif not r.demo and r.state == "play" then
                r.idle += ticks
                if r.idle > STUCK and s.demo and not r.auto_shown then Tutorial.show(r.p) end
                -- The student never stays down, nor does a dummy.
                if f.dead or o and o.dead and s.goal ~= GOAL.KO then
                    r.down = (r.down or 0) + ticks
                    if r.down > 90 then r.down = nil stand(r) tell(r) end
                end
            end
            K.rope(r.me, r.hall, HALF)
        end
    end
end

-- ---- coming and going
local function next_lesson(p) for i in lessons do if not lesson_done(p, i) then return i end end return 1 end
function Tutorial.enter(party, opts)
    F = K.part("fight")
    for _, p in party.members do
        local hall
        for i, h in HALLS do
            local used = false
            for _, r in runs do used = used or r.hall == h end
            if not used and not hall then hall = i end
        end
        if not hall then
            K.say(p, "Every hall is in use. Try again in a moment.", "bad")
            game.after(.3, function() Go.home(p, "full") end)
        else
            runs[p] = {p = p, hall = HALLS[hall], place = "tutorial" .. hall, clock = 0, state = "wait"}
            K.field(runs[p].place, HALLS[hall], HALF)
            K.call("sound", "music", p, "training")
            Tutorial.play(p, opts.lesson or next_lesson(p))
        end
    end
end
function Tutorial.leave(p)
    local r = runs[p]
    if not r then return end
    runs[p] = nil
    if r.ring then game.remove(r.ring) end
    if r.foe then K.remove(r.foe) end
    K.exit(p)
end
function Tutorial.join(p) done[p] = K.call("store", "load", p, "tutorial") or {} end
function Tutorial.control(p, name, down)
    local r = runs[p]
    if name == "use" and down and r and r.state == "play" and not r.demo then Tutorial.show(p) end
end
function Tutorial.skip(p) local r = runs[p] if r and lessons[r.index + 1] then Tutorial.play(p, r.index + 1) end end
function Tutorial.page(p)
    local out = {}
    for i, l in lessons do table.insert(out, {i = i, title = l.title, chapter = l.chapter, level = l.level + 1, level_name = Tutorial.LEVELS[l.level + 1], done = lesson_done(p, i), steps = #l.steps}) end
    return {lessons = out, next = next_lesson(p), now = runs[p] and runs[p].index}
end
function Tutorial.start()
    Go = require("go")
    Go.register("tutorial", Tutorial)
    F = K.part("fight")
    if F.on then watch() end
end
function Tutorial.state(p) return runs[p] end
return Tutorial
