-- world: none
-- The castle's people at their stops, what a player stands at, and what the use key does there.
local DB = require("db")
local L = require("castle_layout")
local Npcs = {}
local mods = {}
local function mod(name)
    if mods[name] == nil then local ok, m = pcall(require, name) mods[name] = ok and type(m) == "table" and m or false end
    return mods[name] or nil
end
local function call(name, fn, ...)
    local m = mod(name)
    if m and m[fn] then
        local ok, a, b = pcall(m[fn], ...)
        if ok then return a, b end
        game.log("npcs " .. name .. "." .. fn .. ": " .. tostring(a))
    end
    return nil
end
-- What each one does while nobody asks: {ticks60 a look lasts, facings...} (0 east, 2 south, turning clockwise); from npc_motion.gd.
local LOOKS = {
    helper = {750, 2, 3, 2, 1, 2, 4}, trainer = {650, 0, 1, 0, 2, 0, 7}, blacksmith = {850, 2, 3, 2, 2, 1}, weapon_master = {1000, 2, 0, 2, 1, 2, 4},
    timeline = {1050, 2, 3, 2, 1, 2}, gambler = {700, 2, 1, 2, 3, 2, 2}, marshal = {850, 2, 1, 2, 0, 2, 3, 2, 4}, steward = {1150, 1, 2, 1, 0, 1},
    gatekeeper = {550, 2, 1, 2, 3, 2, 0, 2, 4}, arena = {700, 2, 3, 2, 1, 7}, duel_pit = {800, 2, 1, 2, 3, 0, 4}, online = {600, 2, 1, 2, 3, 2, 4, 2, 0},
    armory = {950, 2, 3, 2, 4, 2}, kingdom_bank = {1100, 2, 1, 2},
}
-- {act every, starts at, phase, the movement, how often in a row}, ticks60.
local ACTS = {
    blacksmith = {2880, 250, 0, "swing_2", 3}, trainer = {2640, 220, 71, "swing_1", 2}, helper = {2160, 180, 13, "cast", 1}, weapon_master = {2560, 230, 47, "swing_3", 1},
    timeline = {2400, 200, 37, "cast_big", 1}, gambler = {2080, 170, 61, "throw", 2}, marshal = {2480, 200, 83, "swing_1", 2}, gatekeeper = {2720, 240, 101, "block", 1},
    arena = {2400, 200, 53, "roar", 1}, duel_pit = {2240, 190, 89, "swing_1", 1}, online = {2880, 240, 29, "shoot", 1}, armory = {2480, 210, 19, "cast", 1}, kingdom_bank = {2640, 100, 7, "cast", 1}, steward = {2600, 150, 43, "cast", 1},
}
local CAST = {kingdom_bank = "banker"}
local CLOSE, GLANCE = 1.75, 5.75                -- metres (70 and 230 px)
local people, at, said, clock = {}, {}, {}, 0    -- stop -> {id, ...}, player -> stop, player -> the line they see
Npcs.people, Npcs.stops = people, L.spots
-- "Closed for now. ...", or nil: the quests know what a new fighter has to earn first.
function Npcs.closed(p, id)
    local why = call("quests", "closed", p, id)
    return why ~= "" and why or nil
end
function Npcs.at(p) return at[p] end
local function in_castle(p) return call("go", "place", p) == "castle" end
local function find(p, pos)
    local best, stop
    for id, s in L.spots do
        local dx, dz = pos.x - s.x, pos.z - s.z
        local d = math.sqrt(dx * dx + dz * dz) / s.reach
        if d <= 1 and s.verb ~= "" and (not best or d < best) then best, stop = d, id end
    end
    return stop
end
local SIGN = {}                                 -- stop -> function(p): a line of its own instead of the verb
function Npcs.sign(id, fn) SIGN[id] = fn end
local function line(p, id)
    local shut = Npcs.closed(p, id)
    if shut then return L.spots[id].name .. "  -  " .. shut end
    local own = SIGN[id] and SIGN[id](p)
    return "X   " .. L.spots[id].verb .. (own and "  -  " .. own or "") .. (call("trades", "is_yard", id) and "      T   All trades" or "")
end
local HANDLED = {}                              -- stop -> function(p) -> true: something other than a screen
function Npcs.handle(id, fn) HANDLED[id] = fn end
function Npcs.use(p, id)
    local s = L.spots[id]
    if not s then return false end
    local shut = Npcs.closed(p, id)
    if shut then call("ui", "toast", p, shut, "bad") call("sound", "cue", "ui_error", p) return false end
    call("quests", "bump", p, "stop_used", 1, id)
    if HANDLED[id] and HANDLED[id](p) then return true end
    if call("trades", "is_yard", id) then return call("trades", "start", p, id) end
    if call("ui", "stop", p, id) then return true end
    call("ui", "toast", p, s.name .. " has nothing to show yet.", "bad")
    return false
end
function Npcs.control(p, name, down)
    if name ~= "use" and name ~= "order" or not down or not at[p] or not in_castle(p) then return end
    if call("ui", "is_open", p) or call("trades", "working", p) then return end
    if name == "use" then Npcs.use(p, at[p]) elseif call("trades", "is_yard", at[p]) then call("ui", "open", p, "trades", {yard = at[p]}) end
end
local function turn(n, to)
    local d = (to - n.yaw + 540) % 360 - 180
    if math.abs(d) < 1 then return end
    n.yaw += math.clamp(d, -9, 9)
    game.move(n.id, n.pos, n.yaw)
end
local function life(id, n, t60)
    local near, who
    for p, _ in at do
        local e = game.entity(p)
        if e and in_castle(p) then
            local d = math.sqrt((e.pos.x - n.pos.x) ^ 2 + (e.pos.z - n.pos.z) ^ 2)
            if not near or d < near then near, who = d, e end
        end
    end
    local asked = who and at[who.id] == id
    local acts, looks = ACTS[id], LOOKS[id]
    local phase = acts[3]
    if near and (near < CLOSE or asked or near < GLANCE and (t60 + phase * 17) % 1800 < 60) then
        turn(n, math.deg(math.atan2(who.pos.z - n.pos.z, who.pos.x - n.pos.x)))
        return
    end
    turn(n, looks[2 + (t60 + phase * 9) // looks[1] % (#looks - 1)] * 45)
    if near and near < 30 then                  -- nobody watches, nobody acts
        local k = (t60 + phase) % acts[1] - acts[2]
        for r = 0, acts[5] - 1 do if k >= r * 70 and k < r * 70 + 2 then pcall(game.play, n.id, acts[4], {once = true, over = "torso"}) end end
    end
end
function Npcs.start()
    for id, s in L.spots do
        if s.npc then
            local pos = {x = s.npc.x, y = 0, z = s.npc.z}
            local ent = game.spawn{kind = "npc", name = s.name, pos = pos, yaw = s.npc.yaw}
            people[id] = {id = ent, pos = pos, yaw = s.npc.yaw}
            if mod("look") then call("look", "npc", ent, CAST[id] or id) else game.rig(ent, "person_blue") end
            game.label(ent, s.name, {color = "#ffe9b0", size = 18, height = 2.7})
        end
    end
end
function Npcs.join(p) at[p] = false end
function Npcs.leave(p) at[p], said[p] = nil, nil end
function Npcs.tick(dt)
    clock += 1
    local t60 = clock * 2
    for id, n in people do life(id, n, t60) end
    if clock % 4 ~= 0 then return end
    for p in at do
        local e = game.entity(p)
        local stop = e and in_castle(p) and find(p, e.pos) or false
        local busy = call("ui", "is_open", p) or call("trades", "working", p)
        if stop ~= at[p] then at[p] = stop end
        local text = stop and not busy and line(p, stop) or nil
        if text ~= said[p] and not call("trades", "working", p) then
            said[p] = text
            if in_castle(p) then call("ui", "interact", p, text) end
        elseif busy then said[p] = "" end
    end
end
return Npcs
