-- world: none
-- The Duel Pit (docs/design/arena.md, duel_pit.ts): one against one, first to two rounds, between two players of the server or against a
-- ready-made fighter of any level. No XP, no loot, nobody loses anything. The ring is the one in the courtyard's tiltyard while it is free.
-- Go.to(p, "duel", {rival = 1..20, level = n}); Duel.challenge(p, q), Duel.accept(p), Duel.page(p).
local U = require("units")
local DB = require("db")
local K = require("training_kit")
local Duel = {WINS = 2, speed = 1}
local START = 3                         -- metres from the middle (120 px)
local COUNT = 3
local END_SECONDS = 2
local F, Go
local RINGS = {{pos = {x = 0, y = 0, z = 460}, half = {x = 6.6, z = 4.6}}}
do
    local ok, L = pcall(require, "castle_layout")
    local d = ok and L.duel
    if d then table.insert(RINGS, 1, {pos = {x = (d.x0 + d.x1) / 2, y = 0, z = (d.z0 + d.z1) / 2}, half = {x = (d.x1 - d.x0) / 2 - .8, z = (d.z1 - d.z0) / 2 - .8}}) end
end
local duels, asked = {}, {}

local function name(s) return s.p and (K.call("sheet", "char", s.p) or {}).name or s.name end
local function each(d, fn) for i, s in d.sides do if s.p then fn(s.p, i, s) end end end
local function duel_of(p) for _, d in duels do for i, s in d.sides do if s.p == p then return d, i end end end return nil end
Duel.of = duel_of
local function rival_spec(i, level)
    local res = K.preset(i)
    -- A ready-made fighter is a level 30 one: at a lower level it has its share of the stats.
    local spec = K.spec(res, {level = level, share = math.min(1, level / math.max(res.level, 1)), team = "pit2"})
    spec.name = res.display_name
    return spec
end
local function place(d, i)
    local s = d.sides[i]
    local side = i == 1 and -1 or 1
    local pos = {x = d.ring.pos.x + side * START, y = 0, z = d.ring.pos.z}
    local yaw = i == 1 and 0 or math.pi
    if s.f and not s.p then K.remove(s.f) end
    if s.p then
        local spec = K.mine(s.p)
        spec.team = "pit" .. i
        s.f = K.enter(s.p, d.place, spec, pos, yaw)
        K.lock(s.p, true)
    else
        local spec = rival_spec(s.rival, s.level)
        spec.place = d.place
        s.f = K.spawn(spec, pos, yaw, {class = K.class_of(s.rival), ai = "ai/versus", preset = s.rival})
        s.name = spec.name
    end
    s.f.dormant, s.f.locked = "held", true
    s.f.tombstone = false
end
local function round(d)
    d.round += 1
    d.state, d.at, d.shown = "count", d.t + COUNT, nil
    for i in d.sides do place(d, i) end
end
local function score(d)
    each(d, function(p, i)
        K.hud(p, "mode_title", "Duel Pit")
        K.hud(p, "mode_clock", "Round " .. d.round)
        K.hud(p, "mode_right", string.format("You %d : %d %s", d.wins[i], d.wins[3 - i], name(d.sides[3 - i])))
        K.call("hud", "boss", p, d.sides[3 - i].f)
    end)
end
local function begin(a, b)
    local ring
    for _, r in RINGS do
        local used = false
        for _, d in duels do used = used or d.ring == r end
        if not used then ring = ring or r end
    end
    if not ring then return nil end
    Duel.count = (Duel.count or 0) + 1
    local d = {ring = ring, place = "duel" .. Duel.count, sides = {a, b}, wins = {0, 0}, round = 0, t = 0}
    table.insert(duels, d)
    K.field(d.place, ring.pos, ring.half)
    round(d)
    score(d)
    each(d, function(p) K.call("sound", "music", p, "duel") end)
    return d
end
local function drop(d)
    local i = table.find(duels, d)
    if i then table.remove(duels, i) end
    for _, s in d.sides do if not s.p and s.f and F.of(s.f.id) == s.f then K.remove(s.f) end end
end
local function finish(d, winner, why)
    d.state = "done"
    each(d, function(p, i)
        local won = i == winner
        K.cue(won and "jingle_victory" or "jingle_defeat", p)
        local other = d.sides[3 - i]
        K.call("quests", "bump", p, "duels", 1)
        if won then K.call("quests", "bump", p, "duels_won", 1) end
        K.result(p, {title = won and "You win the duel" or "You lose the duel", won = won, lines = {why or string.format("%d : %d against %s", d.wins[i], d.wins[3 - i], name(other)), "A duel costs nothing and pays nothing."},
            buttons = {{id = "again", text = "Rematch"}, {id = "leave", text = "Leave"}}}, function(id)
                if id ~= "again" or not table.find(duels, d) then Go.home(p, "duel") return end
                if other.p then
                    d.again = d.again or {}
                    d.again[i] = true
                    if d.again[1] and d.again[2] then d.wins, d.round, d.again = {0, 0}, 0, nil round(d) score(d)
                    else K.say(p, "Waiting for " .. name(other)) K.say(other.p, name(d.sides[i]) .. " wants a rematch.") end
                else d.wins, d.round = {0, 0}, 0 round(d) score(d) end
            end)
    end)
end
local function round_over(d, winner)
    d.state, d.at = "end", d.t + END_SECONDS
    if winner then d.wins[winner] += 1 end
       each(d, function(p, i)
        K.banner(p, not winner and "Draw" or winner == i and "You win round " .. d.round or name(d.sides[3 - i]) .. " wins round " .. d.round, winner == i and "good" or winner and "bad" or nil, END_SECONDS)
        K.cue("jingle_round_win", p)
    end)
    score(d)
end
function Duel.tick(dt)
    for i = #duels, 1, -1 do
        local d = duels[i]
        d.t += dt * Duel.speed
        local a, b = d.sides[1].f, d.sides[2].f
        if d.state == "count" then
            local left = math.ceil(d.at - d.t)
            if left ~= d.shown and left > 0 then d.shown = left each(d, function(p) K.banner(p, tostring(left), nil, 1) K.cue("ui_click", p) end) end
            if d.t >= d.at then
                d.state = "fight"
                for _, f in {a, b} do f.dormant, f.locked = nil, nil end
                each(d, function(p) K.lock(p, false) K.banner(p, "Fight!", "good", 1) K.cue("jingle_fight", p) end)
            end
        elseif d.state == "fight" then
            if a.dead and b.dead then round_over(d, nil) elseif a.dead or b.dead then round_over(d, a.dead and 2 or 1) end
        elseif d.state == "end" and d.t >= d.at then
            local best = d.wins[1] >= Duel.WINS and 1 or d.wins[2] >= Duel.WINS and 2 or nil
            if best then finish(d, best) else round(d) score(d) end
        end
        -- The rope: nobody leaves the ring.
        if d.state == "fight" then
            for _, s in d.sides do if s.p then K.rope(s.f, d.ring.pos, d.ring.half) end end
        end
    end
end

-- ---- who against whom
function Duel.enter(party, opts)
    F = K.part("fight")
    local p = party.leader
    local a = {p = p}
    local b = opts.other and {p = opts.other} or {rival = opts.rival or math.random(#K.PRESETS), level = U.clamp(opts.level or K.level(p), 1, 30)}
    if opts.other then
        -- The second of the two arrives in the same tick or a moment later: the later one opens the ring.
        if not opts.last then return end
        a, b = {p = opts.other}, {p = p}
        if Go.place(opts.other) ~= "duel" then Go.home(p, "alone") return end
    end
    if not begin(a, b) then
        each({sides = {a, b}}, function(q) K.say(q, "Both rings are taken. Wait for the next round.", "bad") game.after(.3, function() Go.home(q, "full") end) end)
        return
    end
    for i = 2, #party.members do
        local m = party.members[i]
        game.after(.3, function() Go.home(m, "duel") end)
    end
end
function Duel.leave(p)
    local d, i = duel_of(p)
    if d then
        local other = d.sides[3 - i]
        d.sides[i] = {name = name(d.sides[i]), f = d.sides[i].f}
        if other.p and d.state ~= "done" then finish(d, 3 - i, d.sides[i].name .. " has left the ring.") drop(d)
        elseif other.p then K.say(other.p, d.sides[i].name .. " has left the ring.") drop(d) else drop(d) end
    end
    K.exit(p)
end
-- Another player: a question on their screen, a minute to answer it.
function Duel.challenge(p, q)
    if p == q or not game.entity(q) then return "Nobody is there." end
    if Go.place(q) ~= "castle" then return "They are out fighting. Ask again when they are home." end
    if duel_of(p) then return "You are in the ring already." end
    asked[q] = {from = p, till = game.time() + 60}
    local who = name{p = p}
    K.say(q, who .. " challenges you to a duel.", "gold")
    K.call("ui", "ask", q, "A challenge", who .. " challenges you to a duel: first to two rounds. Nothing is lost.", {"Accept", "Not now"}, function(i) if i == 1 then Duel.accept(q) else asked[q] = nil K.say(p, name{p = q} .. " declines.") end end)
    return ""
end
function Duel.accept(q)
    local a = asked[q]
    asked[q] = nil
    if not a or a.till < game.time() or not game.entity(a.from) or Go.place(a.from) ~= "castle" then return "The challenge is over." end
    Go.to(a.from, "duel", {alone = true, other = q})
    game.after(.05, function() Go.to(q, "duel", {alone = true, other = a.from, last = true}) end)
    return ""
end
function Duel.page(p)
    local out = {rivals = {}, players = {}, asked = asked[p] and asked[p].till > game.time() and {name = name{p = asked[p].from}, from = asked[p].from} or nil, level = K.level(p)}
    for i in K.PRESETS do table.insert(out.rivals, {i = i, name = K.preset(i).display_name, class = K.class_of(i), weapon = DB.ref(K.preset(i).weapon)}) end
    for _, q in game.players() do if q ~= p then table.insert(out.players, {p = q, name = name{p = q} or K.name(q), free = Go.place(q) == "castle"}) end end
    return out
end
-- The two marks of the ring in the courtyard: whoever stands on the other one is the rival.
local marks = {}
function Duel.mark(p, i)
    if duel_of(p) then return false end
    local other = marks[1 - i]
    marks[i] = {p = p, till = game.time() + 30}
    if other and other.p ~= p and other.till > game.time() and game.entity(other.p) and Go.place(other.p) == "castle" and U.dist(game.entity(other.p).pos, game.entity(p).pos) < 14 then
        marks = {}
        asked[p] = {from = other.p, till = game.time() + 5}
        Duel.accept(p)
    else K.say(p, "You stand ready. Whoever takes the other mark is your rival; the Pit Marshal knows others.") end
    return true
end
function Duel.watch(p)
    local said = false
    for _, d in duels do
        said = true
        K.say(p, string.format("%s against %s: %d to %d.", name(d.sides[1]), name(d.sides[2]), d.wins[1], d.wins[2]))
    end
    if not said then K.say(p, "The ring is empty. The Pit Marshal finds you a rival.") end
end
function Duel.start() Go = require("go") Go.register("duel", Duel) end
function Duel.state() return duels end
return Duel
