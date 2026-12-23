-- Small helpers shared by Emberwick's scripts.
-- world: none
local U = {}
U.COLOR = {ember = "#ffb14a", tide = "#58c8ff", blast = "#ff6a2a", gale = "#a8ffd0", gloom = "#3be0c8", danger = "#ff4a3a", gold = "#ffe2a0"}
U.hittable = {}    -- things a blow, a bolt or a blast can touch: id -> fn(by, how)
U.scenes = 0
local owns = {}    -- which clip a character was last told to play, so that an old timer never stops a new one
function U.now() return game.time() end
function U.turned(yaw, f, r)   -- metres forward and right -> world x, z
    local a = math.rad(yaw)
    local c, s = math.cos(a), math.sin(a)
    return f * c - r * s, f * s + r * c
end
function U.flat(a, b) return math.sqrt((a.x - b.x) ^ 2 + (a.z - b.z) ^ 2) end
function U.dist(a, b) return math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2 + (a.z - b.z) ^ 2) end
function U.up(p, y) return {x = p.x, y = p.y + y, z = p.z} end
function U.v(t) return {x = t[1] or t.x, y = t[2] or t.y, z = t[3] or t.z} end
function U.yaw_to(a, b) return math.deg(math.atan2(b.z - a.z, b.x - a.x)) end
function U.between(a, b) return math.abs((a - b + 180) % 360 - 180) end
function U.unit(a, b)   -- flat direction from a to b
    local dx, dz = b.x - a.x, b.z - a.z
    local n = math.max(0.001, math.sqrt(dx * dx + dz * dz))
    return dx / n, dz / n, n
end
function U.dir(a, b)    -- direction from a to b
    local dx, dy, dz = b.x - a.x, b.y - a.y, b.z - a.z
    local n = math.max(0.001, math.sqrt(dx * dx + dy * dy + dz * dz))
    return {x = dx / n, y = dy / n, z = dz / n}, n
end
function U.front(e, f, r, y)
    local x, z = U.turned(e.yaw, f, r or 0)
    return {x = e.pos.x + x, y = e.pos.y + (y or 0), z = e.pos.z + z}
end
function U.alive(id) return id and game.entity(id) ~= nil end
function U.pick(list) return list[game.random(#list)] end
function U.rand(a, b) return a + (b - a) * game.random() end
-- play a clip once, then go back to walking and standing
function U.act(id, clip, len)
    if not game.entity(id) then return end
    owns[id] = (owns[id] or 0) + 1
    local mine = owns[id]
    game.play(id, clip)
    if len then game.after(len, function() if owns[id] == mine and game.entity(id) then game.play(id, nil) end end) end
end
function U.rest(id) owns[id] = (owns[id] or 0) + 1 if game.entity(id) then game.play(id, nil) end end
-- a spawned figure becomes a walking character (gravity, pushes) once it is sent somewhere
function U.wake(id) pcall(game.walk_to, id, game.entity(id).pos) end
function U.push(id, m) if game.motion(id) then pcall(game.set_motion, id, m) end end
function U.slow(id, name, how, t) if game.motion(id) then pcall(game.movement_effect, id, name, how, t) end end
function U.face(id, at)
    local e = game.entity(id)
    if e and U.between(e.yaw, U.yaw_to(e.pos, at)) > 4 then game.move(id, e.pos, U.yaw_to(e.pos, at)) end
end
-- the nearest player who can fight
function U.nearest(pos, range)
    local best, bd
    for _, p in game.players() do
        local e = game.entity(p)
        if e and not e.props.dead then
            local d = U.dist(e.pos, pos)
            if d < (range or 1e9) and (not bd or d < bd) then best, bd = p, d end
        end
    end
    return best, bd
end
-- lamps that light what is near them, one per name
local shining = {}
function U.shine(name, at, radius, opts)
    if shining[name] then game.unmark(shining[name]) end
    shining[name] = at and game.light(at, radius, opts) or nil
end
-- words on the screen
local shown = {}
function U.say(p, key, text, seconds)
    for _, q in p and {p} or game.players() do
        local k = q .. key
        shown[k] = (shown[k] or 0) + 1
        local mine = shown[k]
        game.ui_set(q, key, text)
        if seconds and text then game.after(seconds, function() if shown[k] == mine and game.entity(q) then game.ui_set(q, key, nil) end end) end
    end
end
function U.note(p, text, seconds) U.say(p, "note", text, seconds or 4) end
function U.banner(title, sub, seconds) U.say(nil, "banner", title, seconds or 5) U.say(nil, "banner_sub", sub, seconds or 5) end
function U.ping(name, volume) for _, p in game.players() do game.sound_to(p, name, volume or 0.8) end end
-- a story scene: everyone watches, nothing attacks
local S = require("state")
function U.scene(name, after)
    U.scenes += 1
    S.busy = true
    local t = game.cutscene(nil, name) or 0
    for _, p in game.players() do game.ui_set(p, "hud_on", nil) end
    game.after(t, function()
        U.scenes -= 1
        if U.scenes <= 0 then U.scenes = 0 S.busy = false for _, p in game.players() do game.ui_set(p, "hud_on", true) end end
        if after then after() end
    end)
    return t
end
return U
