-- The modes' own test, put into a copy of the game by test.py: chat "modes WHAT ARGS" starts a mode, watches it and says how it went.
local K = require("training_kit")
local Go = require("go")
local F = require("fight")
local out = function(t) game.log("MODES " .. t) end
local watch, worst, count, most = nil, 0, 0, 0
local strong = nil
local function ready(p)
    local S = require("sheet")
    if not S.char(p) then S.create(p, {name = "Test", class = "barbarian"}) end
    require("ui").close(p)
end
local function state(m) return require(m).state() end
local CMD = {}
function CMD.survivor(p, speed, at, class) require("survivor").speed = tonumber(speed) or 1 Go.to(p, "survivor", {at = tonumber(at)}) watch = "survivor" end
function CMD.battle(p, speed, mode, threat)
    local B = require("battle")
    B.speed = tonumber(speed) or 1
    threat = tonumber(threat) or 1
    local kit = {mode = mode, army = {grunt = 20, champion = 7, archer = 6, elite = 3}, gate_percent = 100, soldier_level = 0, archers = 3, archer_percent = 100, open = 5}
    if mode == "attack" then kit.defender = {race = "orc", threat = threat, level = 3, soldiers = 14, walls = 1, watchtower = 2} end
    if mode == "outpost" then kit.outpost = {race = "troll", threat = threat, level = 3, soldiers = 20, fort = 2, garrison = 8} end
    Go.to(p, "battle", {kit = kit, free = true, threat = threat})
    watch = "battle"
end
function CMD.duel(p, rival, level) Go.to(p, "duel", {rival = tonumber(rival), level = tonumber(level)}) watch = "duel" end
function CMD.training(p) Go.to(p, "training", {}) watch = "training" end
function CMD.tset(p, key, step) out("set " .. key .. ": " .. tostring(require("training").set(p, key, tonumber(step)))) end
function CMD.tutorial(p, i) Go.to(p, "tutorial", {lesson = tonumber(i)}) watch = "tutorial" end
function CMD.go(p) require("tutorial").go(p) end
function CMD.show(p) require("tutorial").show(p) end
function CMD.lesson(p, i) require("tutorial").play(p, tonumber(i)) end
function CMD.god(p) local f = F.of(p) f.no_harm = true f.god = true end
function CMD.strong(p, n) strong = tonumber(n) end
function CMD.hurt(p, n) F.hurt(F.of(p), tonumber(n) or 1e6, nil, {true_damage = true}) end
function CMD.pick(p, i) out("pick " .. tostring(require("survivor").pick(p, tonumber(i) or 1))) end
function CMD.order(p, i) out("order " .. tostring(require("battle").order(p, tonumber(i)))) end
function CMD.answer(p, id) K.answer(p, id) require("ui").close(p) end
function CMD.press(p, b) local f = F.of(p) local t = F.nearest(f, 9999) local d = t and {x = t.pos.x - f.pos.x, y = 0, z = t.pos.z - f.pos.z} F.press(f, b, d) F.release(f, b, d) end
function CMD.home(p) Go.home(p, "test") watch = nil end
-- Plays a mode for a player who does nothing: picks cards, fires at what is near, never dies.
local bot
function CMD.bot(p, on) bot = on ~= "off" and p or nil end
game.on("chat", function(p, text)
    local w = string.split(text, " ")
    if w[1] ~= "modes" then return end
    ready(p)
    local fn = CMD[w[2]]
    if not fn then return out("no such order: " .. tostring(w[2])) end
    local ok, err = pcall(fn, p, table.unpack(w, 3))
    if not ok then out("BROKEN " .. w[2] .. ": " .. tostring(err)) end
end)
-- Shows the demo of every step of every lesson and says which do not meet their own goal.
local tour
function CMD.demos(p, from, to) tour = {p = p, i = tonumber(from) or 1, to = tonumber(to) or 17, good = 0, all = 0, bad = {}} Go.to(p, "tutorial", {lesson = tour.i}) watch = nil end
local function tour_on()
    local T = require("tutorial")
    local r = T.state(tour.p)
    if not r then return end
    if tour.showing then
        if r.demo or r.state ~= "play" then return end
        tour.showing = nil
        tour.all += 1
        if r.shown_met then tour.good += 1 else table.insert(tour.bad, r.index .. "." .. r.step) end
        r.met = true                    -- on to the next step
        return
    end
    if r.state == "card" then T.show(tour.p) require("ui").close(tour.p) if r.demo then tour.showing = true else T.go(tour.p) r.met = true end
    elseif r.state == "done" then
        tour.i += 1
        if tour.i > tour.to then out(string.format("demos %d of %d meet their goal; not: %s", tour.good, tour.all, table.concat(tour.bad, " "))) tour = nil return end
        T.play(tour.p, tour.i)
    end
end
-- The last blow for bosses a bot that stands still never reaches.
function CMD.slay(p) for _, f in F.all(F.of(p).place) do if f.boss and f.team ~= "kingdom" then F.hurt(f, 1e6, F.of(p), {true_damage = true}) end end end
local Auto = require("survivor_auto")
local n = 0
game.on("tick", function()
    n += 1
    if tour then tour_on() end
    local used = F.cost + (require("ai").cost or 0)
    count += 1
    most += used
    worst = math.max(worst, used)
    if bot then
        local f = F.of(bot)
        if f then
            f.dmg = strong or f.dmg
            if not f.dead then f.no_harm = true if watch ~= "survivor" then Auto.play(f, F) end end
            local s = watch == "survivor" and require("survivor").hand(bot)
            if s and n % 5 == 0 then require("survivor").pick(bot, 1) end
        end
    end
    if n % 150 ~= 0 or not watch then return end
    local line = string.format("%s: fight and AI ms mean %.1f worst %.1f, fight %.1f", watch, most / count, worst, F.cost)
    worst, count, most = 0, 0, 0
    if watch == "survivor" then
        local r = state("survivor")
        if r then local a = 0 for _, f in r.monsters do if not f.dead then a += 1 end end line ..= string.format(" | t %s act %d alive %d kills %d level %d shards %d bosses %d over %s | mode %.1f horde %.1f", K.clock(r.t / 60), r.act, a, r.kills, r.level, #r.shards, r.bosses, tostring(r.over), require("survivor").cost, require("survivor_horde").cost)
            for _, f in r.monsters do if f.boss and not f.dead then line ..= string.format(" [%s %d/%d at %.0f m]", f.name, f.hp, f.max_hp, K.dist(f.pos, r.seats[1].f.pos)) end end
            -- The last boss is fought at the real pace.
            if r.t >= 72000 then require("survivor").speed = 1 end
        end
    elseif watch == "battle" then
        local w = state("battle")
        if w then local a, b = 0, 0 for _, f in w.soldiers do if not f.dead then a += 1 end end for _, f in w.foes do if not f.dead then b += 1 end end
            line ..= string.format(" | %s t %s wave %d/%d ours %d+%d theirs %d+%d gate %d/%d kills %d over %s", w.mode, K.clock(w.t / 60), w.wave, w.waves, a, #w.reserve, b, #w.queue + #w.defence, w.gate, w.gate_max, w.kills, tostring(w.over)) end
    elseif watch == "duel" then
        local d = state("duel")[1]
        if d then local a, b = d.sides[1].f, d.sides[2].f line ..= string.format(" | %s round %d wins %d:%d hp %d/%d %d/%d", d.state, d.round, d.wins[1], d.wins[2], a.hp, a.max_hp, b.hp, b.max_hp) end
    elseif watch == "tutorial" then
        for _, q in game.players() do local r = require("tutorial").state(q) if r then line ..= string.format(" | lesson %d step %d/%d %s progress %s demo %s met %s", r.index, r.step, #r.lesson.steps, r.state, tostring(r.progress), tostring(r.demo ~= nil), tostring(r.shown_met)) end end
    end
    out(line)
end)

-- "trace": what happens to the two of a lesson, in its own 60ths.
local trace
function CMD.trace(p) trace = p end
for _, name in {"start", "active", "evade", "block", "hit", "refused", "guard_broken"} do
    F.on(name, function(a, b, c)
        local r = trace and require("tutorial").state(trace)
        local f = a and (a.src or a)
        if r and r.state == "play" and f and (f == r.me or f == r.foe) then
            out(string.format("TRACE %s t %d %s %s", name, r.t, f == r.me and "me" or "foe", a.src and a.a.id or name == "refused" and tostring(b) .. " " .. tostring(c) or b and b.a and b.a.id .. " startup " .. b.a.startup .. " wind " .. tostring(b.wind) or ""))
        end
    end)
end
function CMD.challenge(p) for _, q in game.players() do if q ~= p then ready(q) out("challenge " .. tostring(require("duel").challenge(p, q))) end end end
function CMD.accept(p) out("accept " .. tostring(require("duel").accept(p))) end
function CMD.real(p, threat) strong = nil Go.to(p, "battle", {threat = tonumber(threat) or 1}) watch = "battle" end
