-- world: none
-- Your human. He has his day; you have him. He speaks, and a cat hears the words a cat knows.
local P, U, H = require("places"), require("util"), require("house")
local M = { doing = "", still = false }
local SPEED = 5.4
local id, cur, route, seat, pos, yaw, busy, spoke
local LINES = {
    breakfast = { "mrm mrm BREAKFAST, mrm mrm.", "mrm, HUNGRY? mrm mrm." }, dinner_bowl = { "mrm mrm DINNER mrm.", "mrm DINNER, mrm mrm GOOD CAT." },
    coffee = { "mrm... mrm... coffee.", "mrm mrm mrm. *yawn*" }, table = { "mrm mrm NOT ON THE TABLE.", "mrm mrm." },
    work = { "mrm mrm mrm LATE. mrm.", "mrm... mrm? mrm." }, door = { "mrm? mrm mrm BOX.", "mrm mrm mrm. NOBODY." },
    sofa = { "mrm. COME UP mrm?", "mrm mrm, long day, mrm." }, bed = { "GOOD NIGHT mrm mrm.", "mrm mrm. SLEEP." },
    pet = { "GOOD CAT.", "mrm mrm, WHO IS A GOOD CAT?", "mrm mrm SOFT mrm." }, gift = { "mrm! ...mrm. THANK YOU. mrm.", "MRM! mrm mrm... GOOD CAT. mrm." },
    crash = { "*sigh* mrm mrm. NO.", "mrm! NO! mrm... BAD mrm.", "mrm mrm mrm. WHY." }, lap = { "mrm mrm. *scratches your ears*", "GOOD CAT. mrm." },
    full = { "mrm, YOU HAVE FOOD. mrm.", "mrm mrm ALREADY ATE." }, awake = { "mrm... mrm EARLY... mrm." },
    call = {
        { "mrm. mrm mrm... THE SKY. mrm.", "mrm mrm. NO. mrm NOT HERE.", "mrm, THE CAT? mrm mrm. JUST A CAT." },
        { "mrm mrm THE CRATE. mrm.", "mrm? mrm HUMMING mrm mrm.", "mrm. I WILL KEEP IT. mrm." },
        { "mrm... THEY CAME BACK? mrm.", "mrm mrm THE GARDEN. mrm.", "NO. mrm mrm. NOBODY KNOWS." },
        { "mrm mrm THE BUREAU mrm.", "mrm. I AM ONLY mrm mrm.", "mrm... IF I AM GONE, mrm THE CAT." },
    },
}

local graph = {}
for a, b in string.gmatch(P.links, "(%w+) (%w+)") do
    for _, q in { { a, b }, { b, a } } do graph[q[1]] = graph[q[1]] or {} table.insert(graph[q[1]], q[2]) end
end
local function nearest(p)
    local best, d
    for n, q in P.nodes do local e = (q[1] - p.x) ^ 2 + (q[2] - p.z) ^ 2 if not best or e < d then best, d = n, e end end
    return best
end
local function way(from, to)
    local back, list = { [from] = from }, { from }
    for _, n in list do
        if n == to then break end
        for _, m in graph[n] do if not back[m] then back[m] = n list[#list + 1] = m end end
    end
    local out, n = {}, to
    while n ~= from do table.insert(out, 1, n) n = back[n] end
    table.insert(out, 1, from)
    return out
end

function M.say(what)
    local set = type(what) == "table" and what or LINES[what]
    local text = type(set) == "table" and U.pick(set) or set
    game.label(id, nil)
    if spoke then game.unmark(spoke) end
    spoke = game.float_text(id, text, { seconds = 3.6, rise = 0.12, size = 34, color = "#FFF3DC", height = 7.6 })
    game.sound("him_talk", { x = pos.x, y = pos.y + 6, z = pos.z }, 0.9)
    if M.on_say then M.on_say(text) end
end

local function clip(name, o)
    if M.clip ~= name then M.clip = name game.play(id, name, o or { fade = 0.35 }) end
end

function M.start(hour)
    if id and game.entity(id) then game.remove(id) end
    pos, yaw = U.v(16.2, 0, 8), 90
    id = game.spawn { kind = "human", name = "your human", pos = pos, rig = "him", model = "him", yaw = yaw }
    game.set_movement({ scale = 4 }, id)
    M.id, cur, M.clip = id, nil, nil
    M.skip(hour)
end

local function slot_at(hour)
    local s = P.day[1]
    for _, q in P.day do if hour >= q[1] then s = q end end
    return s
end

local function put() game.move(id, pos, yaw) end

local function begin()
    M.still, M.lap, M.standing = true, cur.lap, not cur.seat
    clip(cur[4], cur[4] == "feed" and { once = true, fade = 0.3 } or nil)
    if cur.mug then game.attach(id, "hand_r", "prop_mug", { scale = 0.25, offset = { 0.03, -0.09, 0 } }) end
    if cur[2] == "table" then H.treat({ x = 40.6 + game.random(), y = 0.5, z = 33 }) end                     -- he eats like that
    if LINES[cur[2]] and cur[2] ~= "call" then M.say(cur[2]) end
    if cur[4] == "feed" then H.fill_bowl() M.feeding = 0 H.serve(0) busy = U.now() + 3.2 end
    if cur[2] == "door" then game.sound("door_creak", U.v(50.8, 4, 1), 0.8) end
    if cur[2] == "call" then
        local talk = LINES.call[(M.day - 1) % #LINES.call + 1]
        for i, l in talk do game.after(2 + (i - 1) * 5, function() if cur[2] == "call" then M.say({ l }) end end) end
    end
end

-- Be where the hour says at once: the morning after a sleep
function M.skip(hour)
    cur = slot_at(hour)
    M.doing, route, busy = cur[2], nil, nil
    M.rise, M.turning, M.errand, M.back = nil, nil, nil, nil                  -- he may have been on his way
    game.detach(id)
    local s, n = cur.seat, P.nodes[cur[3]]
    if s then pos, yaw = U.v(s[1], s.y or 0, s[2]), s.yaw else pos, yaw = U.v(n[1], 0, n[2]), cur.yaw end
    seat = s
    put()
    M.still, M.lap, M.standing = true, cur.lap, not s
    clip(cur[4] == "feed" and "idle" or cur[4])
    if cur.once then if H.food <= 0 then H.fill_bowl() end M.done, seat = cur, nil pos, yaw = U.v(n[1], 0, n[2]), -90 put() cur = { 0, "idle", cur[3], "idle", yaw = -90 } end
end

local function leave(to)
    M.still, M.lap = false, false
    game.detach(id)
    if seat then
        local n = P.nodes[nearest(pos)]
        if cur then n = P.nodes[cur[3]] end
        pos = U.v(n[1], 0, n[2])
        route = { }
        M.rise = { from = U.v(seat[1], seat.y or 0, seat[2]), to = pos, t = 0 }
        pos = M.rise.from
        seat = nil
    end
    local start = M.rise and M.rise.to or pos
    route = way(nearest(start), to)
end

function M.tick(dt, hour, day)
    M.day = day
    local s = slot_at(hour)
    if M.feeding then M.feeding = M.feeding + dt H.serve(M.feeding) if M.feeding > 1 then M.feeding = nil end end
    if busy and U.now() < busy then return end
    if busy then busy = nil if M.clip == "feed" then M.done = cur leave(cur[3]) cur = { 0, "idle", cur[3], "idle", yaw = -90 } elseif M.clip == "pet" or M.clip == "sigh" then clip(cur[4]) end end
    if M.errand and not route then                                        -- called to an empty bowl
        M.errand = nil
        leave("K6")
        M.back, cur = true, { 0, "dinner_bowl", "K6", "feed", seat = { 49.4, 19.4, yaw = 180 }, once = true }
    elseif s ~= cur and s ~= M.done and not (M.back and route) and not route then
        leave(s[3])
        cur, M.back, M.done = s, nil, nil
    end
    M.doing = route and "walking" or cur[2]
    if M.rise then
        local r = M.rise
        r.t = math.min(1, r.t + dt / 0.9)
        local k = r.t * r.t * (3 - 2 * r.t)
        pos = U.v(r.from.x + (r.to.x - r.from.x) * k, r.from.y + (r.to.y - r.from.y) * k, r.from.z + (r.to.z - r.from.z) * k)
        clip(r.clip or "idle", { fade = 0.7 })
        if r.yaw then yaw = U.turn(yaw, r.yaw, 260 * dt) end
        put()
        if r.t >= 1 then M.rise = nil if r.sit then seat, yaw = r.sit, r.yaw put() begin() end end
        return
    end
    if route then
        local n = P.nodes[route[1]]
        local dx, dz = n[1] - pos.x, n[2] - pos.z
        local d = math.sqrt(dx * dx + dz * dz)
        if d < SPEED * dt then
            pos = U.v(n[1], 0, n[2])
            table.remove(route, 1)
            if #route == 0 then
                route = nil
                if cur.seat then M.rise = { from = pos, to = U.v(cur.seat[1], cur.seat.y or 0, cur.seat[2]), t = 0, sit = cur.seat, yaw = cur.seat.yaw, clip = cur[4] ~= "feed" and cur[4] or "idle" }
                else M.turning = cur.yaw end
            end
        else
            clip(U.rate < 1 and "walk_slow" or "walk")
            yaw = U.turn(yaw, U.yaw(dx, dz), 300 * dt)
            pos = U.v(pos.x + dx / d * SPEED * dt, 0, pos.z + dz / d * SPEED * dt)
            M.steps = (M.steps or 0) + dt
            if M.steps > 0.5 then M.steps = 0 game.sound("step_shoe", pos, 0.8) end
        end
        put()
    elseif M.turning then
        clip("idle")
        yaw = U.turn(yaw, M.turning, 320 * dt)
        put()
        if math.abs((yaw - M.turning + 540) % 360 - 180) < 2 then M.turning = nil begin() end
    end
end

function M.pos() return pos end
function M.asleep() return M.still and M.clip == "sleep" end
function M.free() return M.still and M.standing and not busy end
-- Where a cat lies on his lap
function M.lap_at()
    if M.still and cur.lap then return U.v(13.9, 1.9, 25.62), 90 end          -- on the sofa, right under his hand
end
function M.stroke(on) if M.still and cur.lap then clip(on and "stroke" or cur[4], { fade = 0.4 }) end end

function M.pet()
    if not M.free() then return false end
    clip("pet")
    busy = U.now() + 3.1
    M.say("pet")
    return true
end
function M.gift()
    if M.free() then clip("sigh") busy = U.now() + 2.4 end
    M.say("gift")
end
function M.crash(at)
    if M.asleep() then return end
    if U.flat(at, pos) < 30 then
        if M.free() then clip("sigh") busy = U.now() + 2.4 end
        game.after(0.7, function() M.say("crash") end)
    end
end
-- A cat calls. An empty bowl is worth getting up for, now and then.
function M.called(at, hour)
    if U.flat(at, pos) > 26 then return end
    if M.asleep() then
        if hour > 5 and hour < 6.9 then M.say("awake") return "wake" end
        return
    end
    if H.food > 0 then if game.random() < 0.4 then M.say("full") end return end
    if not route and not M.errand and not M.rise and (M.fed or -99) < game.time() - 60 then M.fed = game.time() M.errand = true M.say({ "mrm? HUNGRY? mrm mrm." }) return "food" end
end

return M
