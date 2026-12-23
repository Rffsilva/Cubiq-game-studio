-- The story: who says what when, winning the flames, the keepers' gate, the ending.
-- world: none
local U = require("util")
local Look = require("look")
local S = require("state")
local C = require("cast")
local F = require("foes")
local H = require("hero")
local T = require("things")
local B = require("bosses")
local L = require("stage")
local health = require("kit/health")
local Y = {}

local TEACH = {
    tide = {"THE TIDE FLAME", "Right mouse: water turns to ice you can cross, for a while. It freezes foes too.", 2, "tide"},
    blast = {"THE BLAST FLAME", "Right mouse: throw a bomb. Cracked rock falls to it.", 3, "blast"},
    gale = {"THE GALE FLAME", "Hold jump in the air to glide. Rising wind carries you up. Right mouse: a gust, or a second leap.", 4, "gale"},
}
-- ------------------------------------------------------------------ the three flames
local stands = {}
local function stand_flame(q)
    local s = stands[q.what]
    s.id = game.spawn{kind = "pedestal", name = q.name, pos = q.pos, model = "pedestal"}
    if not S.flames[q.what] then
        s.flame = game.spawn{kind = "flame", name = "the " .. q.what .. " flame", pos = {q.pos[1], q.pos[2] + 1.2, q.pos[3]}, model = "flame_" .. q.what, script = "thing", props = {what = "caged until its keeper falls"}}
        game.light(s.flame, 11, {color = U.COLOR[q.what], strength = 1.8, flicker = 0.3, height = 0.4})
        T.usable(s.flame, function(p) Y.take(p, q) end)
    end
end
local GUARD = {tide = "bellringer", blast = "cinder", gale = "vane"}
function Y.take(p, q)
    local what = q.what
    if S.flames[what] then return end
    if not S.done["boss_" .. GUARD[what]] then U.note(p, "The dark holds it fast. Whoever guards it must fall first.", 3) game.sound_to(p, "low_health", 0.4) return end
    local s = stands[what]
    local t = TEACH[what]
    local at = U.v(q.pos)
    S.flames[what] = true
    S.save()
    game.sound("flame_won", at, 1)
    if game.entity(s.flame) then game.remove(s.flame) end
    U.act(p, "cheer", 2)
    game.effect("lamp_burst", U.up(at, 1.4))
    U.scene("won_" .. what, function()
        H.choose(p, what)
        for o in H.list do H.choose(o, what) H.list[o].fuel = H.max_fuel() end
        H.refresh_all()
        U.banner(t[1], t[2], 9)
        S.flag(what)
        T.reset_groups()
    end)
end

-- ------------------------------------------------------------------ the keepers' gate
local gate = {ids = {}}
local function socket_flames(from)
    for _, q in T.by_kind.socket or {} do
        if S.flames[q.name] then
            local id = game.spawn{kind = "gate_flame", name = "the " .. q.name .. " flame in the gate", pos = from or {q.pos[1], q.pos[2] - 0.4, q.pos[3] + 0.4}, model = "flame_" .. q.name}
            game.light(id, 7, {color = U.COLOR[q.name], strength = 1.3, flicker = 0.3, height = 0.4})
            if from then
                for i = 1, 30 do game.after(0.3 + i / 20, function() if game.entity(id) then local k = i / 30 local h = math.sin(k * math.pi) * 1.5
                    game.move(id, {from.x + (q.pos[1] - from.x) * k, from.y + (q.pos[2] - 0.4 - from.y) * k + h, from.z + (q.pos[3] + 0.4 - from.z) * k}) end end) end
            end
        end
    end
end
local function open_gate()
    game.sound("door_open", {0, 8, -77}, 1)
    for i = 1, 60 do
        game.after(i / 20, function() for _, id in gate.ids do if game.entity(id) then if i == 60 then game.remove(id) else game.move(id, {0, 6 + 4.6 * i / 60, -76.95}) end end end end)
    end
end
local function use_gate(p)
    if S.is("q_gate") then return end
    if S.count_flames() < 3 then
        U.note(p, "Three cold sockets. " .. (3 - S.count_flames()) .. " of the flames " .. (S.count_flames() == 2 and "is" or "are") .. " still out there.", 4)
        return
    end
    S.flag("gate")
    if game.entity(gate.use) then game.remove(gate.use) end
    U.scene("gate", nil)
    game.after(1.2, function() socket_flames(U.up(game.entity(p) and game.entity(p).pos or {x = 0, y = 6, z = -72}, 1.6)) game.sound("brazier_light", {0, 10, -76}, 1) end)
    game.after(3.6, open_gate)
end

-- ------------------------------------------------------------------ people
local START = {}
local function by_flames(p, names) return names[S.count_flames() + 1] or names[#names] end
function START.bram(p)
    if S.is("q_dawn") then return "dawn" end
    if not S.is("q_bram") then return "first" end
    if S.is("q_gate") then return "gate" end
    return by_flames(p, {"again", "tide", "blast", "gale"})
end
function START.etta(p) if S.is("q_dawn") then return "dawn" end return S.bun_max == 0 and "first" or by_flames(p, {"again", "tide", "blast", "gale"}) end
function START.hob(p)
    game.set_data(p, "glimmers_now", S.glimmers)
    game.set_data(p, "pole1", S.pole == 0 and S.glimmers >= 60 or nil)
    game.set_data(p, "pole2", S.pole == 1 and S.glimmers >= 140 or nil)
    game.set_data(p, "pole1_no", S.pole == 0 and S.glimmers < 60 or nil)
    game.set_data(p, "pole2_no", S.pole == 1 and S.glimmers < 140 or nil)
    if S.is("q_dawn") then return "dawn" end
    if S.pole >= 2 then return "done" end
    return game.data(p, "met_hob") and "again" or "first"
end
function START.oda(p) if S.is("q_dawn") then return "dawn" end return not game.data(p, "met_oda") and "first" or by_flames(p, {"again", "tide", "blast", "gale"}) end
function START.pip(p)
    if S.is("q_dawn") then return "dawn" end
    if game.data(p, "quest_cat_done") or S.is("cat_home") then return "after" end
    if S.is("q_cat_found") then return "found" end
    return game.data(p, "quest_cat") and "waiting" or "first"
end
function START.tam(p) if S.is("q_dawn") then return "dawn" end return S.flames.blast and "after" or game.data(p, "met_tam") and "again" or "first" end
function START.maren(p) return S.is("q_dawn") and "after" or "first" end

T.on_talk = function(p, who, id)
    if who == "soot" then
        game.sound("cat_meow", game.entity(id).pos, 0.9)
        if S.is("cat_home") then U.note(p, "Soot allows it. Once.", 3)
        elseif game.data(p, "quest_cat") then
            S.flag("cat_found")
            game.remove(id)
            U.note(p, "Soot climbs inside your coat and is asleep at once.", 4)
        else U.note(p, "A black cat. It looks at you as if you were late.", 3) end
        return
    end
    U.face(id, game.entity(p).pos)
    T.talking(who, true)
    game.sound_to(p, "ui_ok", 0.5)
    game.talk(p, who, START[who](p))
end
game.on("choice", function(p, dialogue, node, index)
    if dialogue == "hob" then
        for i, cost in {60, 140} do
            if game.data(p, "buy_pole" .. i) then
                game.set_data(p, "buy_pole" .. i, nil)
                if S.pole == i - 1 and S.glimmers >= cost then
                    S.glimmers -= cost
                    S.pole = i
                    S.save()
                    H.refresh_all()
                    game.sound("hit_gloom", game.entity(p).pos, 1)
                    U.banner(i == 1 and "The pole is shod in iron" or "The pole is shod in lamp steel", "Your blows land harder.", 4)
                end
            end
        end
    end
end)
game.on("talk_end", function(p, who)
    T.talking(who, false)
    local n = T.people[who]
    if n and game.entity(n.id) and who ~= "maren" then game.after(1.5, function() if game.entity(n.id) then game.move(n.id, n.q.pos, n.yaw) end end) end
    if who == "bram" then S.flag("bram") end
    if who == "etta" and S.bun_max == 0 then
        S.bun_max, S.buns = 3, 3
        S.save() H.refresh_all()
        U.banner("Etta's buns", "Press 5 to eat one. Lamps fill the bag again.", 5)
        game.sound_to(p, "heart_up", 0.6)
    end
    if who == "pip" and game.data(p, "cat_home") and not S.is("cat_home") then
        S.set("cat_home")
        T.gain(50, game.entity(p).pos)
        U.note(p, "+50 glimmers, warm from a small pocket.", 4)
        local at = T.people.pip and T.people.pip.q.pos
        if at then T.person({kind = "npc", who = "soot", name = "soot", pos = {at[1] + 0.8, at[2], at[3] + 0.5}, yaw = 60}) end
    end
    if who == "maren" and not S.is("q_dawn") then S.flag("maren") U.note(p, "Light the great lamp.", 5) end
end)
game.on("quest_done", function() U.ping("quest_done", 0.7) end)

-- ------------------------------------------------------------------ bosses won, the ending
B.on_won.bellringer = function() game.after(4, function() U.note(nil, "The cage of dark is gone. Take the tide flame.", 5) end) end
B.on_won.cinder = function() game.after(4, function() U.note(nil, "The way to the blast flame is open.", 5) end) end
B.on_won.vane = function() game.after(4, function() U.note(nil, "The wind has dropped. Take the gale flame.", 5) end) end
local function maren()
    local q = T.named.maren
    T.person(q)
end
local great = {}
local function stand_great()
    local q = T.named.great_lamp
    if not q then return end
    if great.id and game.entity(great.id) then game.remove(great.id) end
    local lit = S.is("q_dawn")
    if lit then
        great.id = game.spawn{kind = "great_flame", name = "the great light", pos = q.pos, model = "flame_ember", scale = 2.6}
        game.light(great.id, 40, {color = "#ffd9a0", strength = 4, height = 1.5})
        game.fill({q.pos[1], q.pos[2] + 1, q.pos[3]}, 0.6, "lamp_glow")
    elseif S.is("boss_mothking") then
        great.id = game.spawn{kind = "great_lamp", name = "the great lamp (dark)", pos = {q.pos[1], q.pos[2] - 1.1, q.pos[3]}, script = "thing", size = {2, 2.4, 2}}
        T.usable(great.id, function(p) Y.ending(p) end)
    end
end
B.on_won.mothking = function()
    S.flag("king")
    game.after(6, function() maren() stand_great() U.note(nil, "Somebody is stirring behind the lamp.", 5) end)
end
function Y.ending(p)
    if S.is("q_dawn") then return end
    if not S.is("q_maren") then S.flag("maren") end
    game.sound("flame_won", U.v(T.named.great_lamp.pos), 1)
    U.act(p, "light", 1.3)
    game.after(0.7, function()
        S.flag("dawn")
        stand_great()
        B.stand_mirrors()
        game.effect("lamp_burst", U.v(T.named.great_lamp.pos))
        F.clear()
        U.scene("ending", function()
            local lit, all = T.lamp_count()
            for _, o in game.players() do
                game.set_prop(o, "won", 1)
                game.ui_set(o, "end_lamps", lit .. " of " .. all .. " lamps lit")
                game.ui_set(o, "end_pages", S.pages .. " of " .. T.page_count .. " pages of the log")
                game.ui_set(o, "end_glim", S.glimmers .. " glimmers in your pocket")
                game.ui_set(o, "end_time", math.floor(U.now() / 60) .. " minutes, " .. (H.deaths or 0) .. (H.deaths == 1 and " fall" or " falls"))
                game.ui_set(o, "ended", true)
            end
            game.track("win", p)
        end)
    end)
end
-- the journal (I) and the menu (Esc)
local function shut(p)
    local h = H.list[p]
    if not h or not h.menu then return end
    if h.menu == "menu" then game.ui(p, "hud") end
    H.menu(p, nil)
    game.ui_set(p, "journal", nil)
    game.sound_to(p, "ui_ok", 0.6)
end
local function journal(p)
    H.menu(p, "journal")
    game.sound_to(p, "ui_move", 0.6)
    local lit, all = T.lamp_count()
    local text = {}
    for i = 1, S.pages do table.insert(text, i .. ".  " .. T.PAGES[(i - 1) % #T.PAGES + 1]) end
    game.ui_set(p, "j_pages", #text > 0 and table.concat(text, "\n") or "No pages of Maren's log yet.")
    game.ui_set(p, "j_lamps", "Lamps lit   " .. lit .. " / " .. all)
    game.ui_set(p, "j_hearts", "Lamp hearts   " .. S.hearts .. "      Lamp oil   " .. S.oil .. "      Pole   " .. ({"ash wood", "shod in iron", "lamp steel"})[S.pole + 1])
    local got = {}
    for _, f in S.FLAMES do if S.flames[f] then table.insert(got, H.NAMES[f] .. ": " .. H.WHAT[f]) end end
    game.ui_set(p, "j_flames", table.concat(got, "\n"))
    game.ui_set(p, "journal", true)
end
game.on("action", function(p, which)
    local h = H.list[p]
    if not h then return end
    if which == "inventory" and not S.busy then
        if h.menu then shut(p) else journal(p) end
    elseif which == "menu" then
        -- Esc also presses a "close" button, before or after this: once shut, it stays shut for a moment
        if h.menu then shut(p) return end
        if U.now() - (h.shut or -9) < 0.3 or game.end_talk(p) then return end
        H.menu(p, "menu")
        Look.show(p)
        game.ui_set(p, "m_note", if B.now then "No way back to the lamp in the middle of a fight." elseif S.paused then "Nothing can hurt you while this is open." else "The others play on.")
        game.sound_to(p, "ui_move", 0.6)
        game.ui(p, "menu")
    end
end)
game.on("ui_click", function(p, id)
    if id == "end_close" then game.ui_set(p, "ended", nil) game.sound_to(p, "ui_ok", 0.6) U.note(p, "The island is yours to walk. Everyone would like a word.", 6)
    elseif id == "close" then shut(p)
    elseif id == "m_journal" then shut(p) journal(p)
    elseif id == "m_look" then Look.set(not Look.smooth) game.sound_to(p, "ui_ok", 0.6)
    elseif id == "m_quit" then S.flush() game.quit(p)
    elseif (id == "to_lamp" or id == "m_lamp") and not S.busy and not B.now and H.list[p] then      -- for anyone who is stuck: nothing is lost, only the way
        shut(p)
        local e = game.entity(p)
        local at = e and e.props.checkpoint
        H.list[p].gliding = nil
        if not at then return end
        game.set_motion(p, nil)
        game.move(p, U.up(at, 0.1))
        game.sound_to(p, "checkpoint", 0.7)
        U.note(p, "You follow the light back to the last lamp.", 3)
    end
end)
T.on_crack.pass_2 = function() S.flag("pass") U.note(nil, "The cliff road is open.", 4) end
T.on_crack.pass_1 = T.on_crack.pass_2
T.on_crack.pass_3 = T.on_crack.pass_2
T.on_lamp = function(q)
    if q.name == "lamp_beach" then S.flag("lamp") end
    if q.name == "mine_mouth_lamp" then S.flag("ford") end
    if q.name == "watch_room" then S.flag("climb") end
end

function Y.build()
    for _, q in T.by_kind.flame or {} do stands[q.what] = {q = q} stand_flame(q) end
    if S.is("q_gate") then socket_flames()
    else
        gate.ids[1] = game.spawn{kind = "platform", name = "keepers_gate", pos = {0, 6, -76.95}, size = {4.6, 4.8, 0.6}}
        gate.ids[2] = game.spawn{kind = "door", name = "the keepers' gate (shut)", pos = {0, 6, -76.95}, yaw = 90, model = "gate_door", scale = 0.74}
        gate.use = game.spawn{kind = "gate", name = "keepers_gate_sockets", pos = {0, 6, -75.4}, script = "thing", size = {3, 3, 0.4}, props = {what = "three sockets for three flames"}}
        T.usable(gate.use, use_gate)
    end
    B.stand_mirrors()
    stand_great()
    if S.is("boss_mothking") then maren() end
    if S.is("cat_home") then local at = T.named.pip.pos T.person({kind = "npc", who = "soot", name = "soot", pos = {at[1] + 0.8, at[2], at[3] + 0.5}, yaw = 60}) end
end
return Y
