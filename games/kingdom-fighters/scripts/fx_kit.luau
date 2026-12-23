-- world: none
-- What effects are put together from: forms (one rig, its clips move the pieces), flat plates, followers, and the
-- budgets that keep them cheap. Everything here is in metres and seconds. Forms are 1 m in radius and drawn by
-- their scale, so what is drawn is as big as what hits.
local U = require("units")
local K = {}
local MAX_THINGS, MAX_MARKS, MAX_LIGHTS, MAX_BURSTS = 260, 90, 8, 14     -- the engine sends a player 16 particle effects a tick
local SIGHT2 = 34 * 34
local cos, sin, max, min, sqrt, deg, floor = math.cos, math.sin, math.max, math.min, math.sqrt, math.deg, math.floor
-- What is shown, by a number of our own: a parked entity comes back under a new one, so an old number never touches it.
local things, count, last = {}, 0, 1e9        -- number (above any entity's id) -> {id, till, f, y, turn, key, clip}
-- Every call that touches a rig (spawn, attach, play) costs the engine 0.25 to 0.5 ms, a form takes up to 17 of them.
-- Hiding, moving and scaling are nearly free: so finished forms are hidden and shown again.
local parked, resting, MAX_RESTING = {}, 0, 170         -- key -> {{id, clip, since}}
local marks, lights = {}, {}
local bursts = 0
local eyes = {}
local now = 0
K.stats = {skipped = 0, most = 0}

-- Nobody near: nothing to draw.
function K.seen(pos)
    for _, e in eyes do
        local x, z = e.x - pos.x, e.z - pos.z
        if x * x + z * z < SIGHT2 then return true end
    end
    return false
end
function K.room(n) return count + (n or 1) <= MAX_THINGS end
local function at(pos, y) return {x = pos.x, y = (pos.y or 0) + (y or 0), z = pos.z} end
K.at = at
function K.ahead(pos, yaw, d, side)
    return {x = pos.x + cos(yaw) * d - sin(yaw) * (side or 0), y = pos.y or 0, z = pos.z + sin(yaw) * d + cos(yaw) * (side or 0)}
end

-- A plate grows thicker with its size: a big one is let into the ground so that its top stays low.
local function sunk(y, size) return (y or 0) - max(0, size / 64 - 0.02) end
-- o = {model or rig, pos, y, yaw (radians), scale, seconds, follow = fighter, clip, vital}: vital things (warnings, zones, shots) come even when it is full.
function K.put(o)
    if not o.vital and (count >= MAX_THINGS or not K.seen(o.pos)) then K.stats.skipped += 1 return nil end
    if count >= MAX_THINGS + 120 then return nil end
    if o.flat then o.y = sunk(o.y, o.scale) end
    local size = U.clamp(o.scale or 1, 0.02, 16)
    local list = o.key and parked[o.key]
    local old = list and list[1]
    local id, clip, reused
    if old and now - old[3] > 0.1 then          -- hidden long enough for every player's window to know
        table.remove(list, 1)
        resting -= 1
        id, clip, reused = old[1], old[2], true
        game.set_movement({scale = size}, id)
        game.move(id, at(o.pos, o.y), deg(o.yaw or 0))
        game.show(id)
    else id = game.spawn{kind = "fx", name = "", model = o.model, rig = o.rig, pos = at(o.pos, o.y), yaw = deg(o.yaw or 0), scale = size} end
    if o.clip and (o.clip ~= clip or o.clip ~= "loop") then game.play(id, o.clip) end
    last += 1
    things[last] = {id = id, key = o.key, clip = o.clip, till = o.seconds and now + o.seconds or math.huge, f = o.follow, y = o.y or 0, turn = o.turn}
    count += 1
    if count > K.stats.most then K.stats.most = count end
    return last, reused
end
function K.drop(id)
    local t = id and things[id]
    if not t then return end
    things[id] = nil
    count -= 1
    if not t.key or resting >= MAX_RESTING then game.remove(t.id) return end
    game.hide(t.id)
    resting += 1
    if not parked[t.key] then parked[t.key] = {} end
    table.insert(parked[t.key], {t.id, t.clip, now})
end
function K.keep(id, seconds) if id and things[id] then things[id].till = now + seconds end end
function K.has(id) return id ~= nil and things[id] ~= nil end
function K.shift(id, pos, y, yaw) if id and things[id] then game.move(things[id].id, at(pos, y), yaw and deg(yaw)) end end

-- Forms: which of their parts carry which model. `keep` pieces stay about their real size however large the form is.
local DOWN = {0, -90, 0}
local FORMS = {
    wave = {14, "crest_", life = 0.5}, nova = {12, "ray_", c = "orb_", life = 0.45}, spin = {3, "blade_", loop = true}, arc = {0, "cut_", life = 0.3}, lance = {0, "shard_", life = 0.32},
    pillar = {9, "slat_", life = 0.8}, zap = {0, "zap_", q = "zap_", life = 0.3}, spikes = {15, "spike_", life = 1.15}, flames = {15, "tongue_", loop = true, keep = true},
    fireline = {5, "tongue_", loop = true}, breath = {15, "tongue_", loop = true, keep = true}, rain = {14, nil, life = 1, keep = true, turn = DOWN}, meteor = {0, nil, life = 0.75},
    slam = {0, "hammer_", life = 0.45}, punch = {0, nil, life = 0.35}, rune = {0, nil, part = "f", loop = true}, tornado = {5, "whirl", loop = true}, ward = {6, "ward_", loop = true},
    turn_spin = {0, nil, loop = true}, turn_roll = {0, nil, loop = true}, turn_drill = {0, nil, loop = true}, bob = {0, nil, loop = true}, vortex = {-1, loop = true}, clock = {-1, loop = true}, stars = {-1, loop = true},
}
-- Elements a form has no pieces for use the nearest that has.
local AS = {
    spikes = {blunt = "blunt", ice = "ice", nature = "nature", fire = "fire", lightning = "ice", arcane = "ice", night = "ice", sacred = "fire", holy = "fire"},
    tongue = {fire = "fire", holy = "holy", arcane = "arcane", ice = "ice", nature = "nature", night = "night", sacred = "sacred", lightning = "ice", ki = "nature", rage = "fire", saffron = "fire"},
    hammer = {blunt = "blunt", holy = "holy", nature = "nature", fire = "fire", saffron = "saffron", rage = "rage", sacred = "holy"},
    whirl = {nature = "nature", slash = "slash", ice = "ice", fire = "fire", night = "night", ki = "nature", lightning = "ice", arcane = "night"},
    ward = {holy = "holy", arcane = "arcane", stun = "stun", ice = "ice", nature = "nature", ki = "nature", sacred = "holy", saffron = "stun", night = "arcane", lightning = "ice"},
}
AS.flames, AS.fireline, AS.breath, AS.slam, AS.tornado = AS.tongue, AS.tongue, AS.tongue, AS.hammer, AS.whirl
local DEFAULT = {spikes = "blunt", flames = "fire", fireline = "fire", breath = "fire", slam = "blunt", tornado = "slash", ward = "stun"}
-- o as in put, and: el (element), model (for forms that carry one thing), piece (its size), clip.
function K.form(name, o)
    local F = FORMS[name]
    if F.loop == nil and not o.seconds then o.seconds = F.life end
    local model, piece = o.model, o.piece
    o.rig, o.model, o.clip = "fx_" .. name, nil, o.clip or (F.loop and "loop" or "go")
    local el = o.el or "blunt"
    if AS[name] then el = AS[name][el] or DEFAULT[name] end
    local n, m = F[1], model and "fx_" .. model or F[2] and "fx_" .. F[2] .. el
    -- Steps of a fifth, so that forms of nearly one size share the parked ones.
    local s = piece or F.keep and floor(max(0.2, min(1.4, 1 / sqrt(o.scale or 1))) * 5 + 0.5) / 5 or 1
    local tilt = o.tilt or F.turn
    o.key = table.concat({name, m or "", el, s, o.pieces or n, tilt and table.concat(tilt, ",") or ""}, " ")
    if name == "rune" or name == "vortex" or name == "clock" then o.y = sunk(o.y, o.scale or 1) end
    local id, reused = K.put(o)
    if not id or reused or n < 0 then return id end
    local e, how = things[id].id, {scale = s, turn = tilt}
    if n == 0 then game.attach(e, F.part or "p", m, how)
    elseif name == "tornado" then for i = 0, 4 do game.attach(e, "p" .. i, "fx_whirl" .. i .. "_" .. el, how) end
    else for i = 0, (o.pieces or n) - 1 do game.attach(e, "p" .. i, m, how) end end
    if F.c then game.attach(e, "c", "fx_" .. F.c .. el, how) end
    if F.q then game.attach(e, "q", "fx_" .. F.q .. el, how) end
    return id
end
-- A flat plate whose size may change: K.size(id, model, metres).
function K.plate(model, pos, y, radius, seconds, vital, yaw)
    return K.put{model = "fx_" .. model, pos = pos, y = y, scale = radius, seconds = seconds, vital = vital, yaw = yaw, flat = true}
end
-- An entity that only carries: its load can grow without a new entity.
function K.grower(model, pos, y, size, seconds, yaw)
    local id = K.put{rig = "fx_hold", pos = pos, y = y - 0.004, seconds = seconds, vital = true, yaw = yaw}
    if id then K.size(id, model, size) end
    return id
end
function K.size(id, model, size)
    if id and things[id] then
        size = U.clamp(size, 0.05, 10)
        game.attach(things[id].id, "p", "fx_" .. model, {scale = size, offset = {0, -max(0, size / 128 - 0.02), 0}})
    end
end

-- Particles. weight 1 is decoration (goes first), 3 is always shown.
function K.burst(name, pos, y, dir, weight)
    if bursts >= (weight == 3 and MAX_BURSTS or weight == 2 and 11 or 7) or not K.seen(pos) then return end
    bursts += 1
    game.effect("kf_" .. name, at(pos, y), dir)
end
local function mark(id, seconds, list) table.insert(list, {id, now + seconds}) return id end
function K.ring(pos, r0, r1, color, seconds, size)
    if #marks >= MAX_MARKS or not K.seen(pos) then return end
    return mark(game.ring(at(pos, 0.06), max(0.05, r0), {color = color, seconds = seconds, size = size or 4, to_radius = r1}), seconds, marks)
end
function K.beam(a, b, color, seconds, size)
    if #marks >= MAX_MARKS or not (K.seen(a) or K.seen(b)) then return end
    return mark(game.beam(a, b, {color = color, seconds = seconds, size = size or 5}), seconds, marks)
end
-- Lightning between two points: a crooked line in pieces, drawn in the glow and again thinner in the core.
function K.bolt(a, b, color, core, seconds, size)
    local d = sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2 + (a.z - b.z) ^ 2)
    local n, p = U.clamp(floor(d / 1.3), 2, 6), a
    local w = min(0.5, d * 0.09)
    for i = 1, n do
        local k = i / n
        local q = i == n and b or {x = U.lerp(a.x, b.x, k) + (game.random() - 0.5) * 2 * w, y = U.lerp(a.y, b.y, k) + (game.random() - 0.5) * w, z = U.lerp(a.z, b.z, k) + (game.random() - 0.5) * 2 * w}
        K.beam(p, q, color, seconds, size or 7)
        K.beam(p, q, core, seconds, (size or 7) * 0.4)
        p = q
    end
end
function K.light(pos, radius, color, strength, seconds, weight)
    if #lights >= (weight == 3 and MAX_LIGHTS or 5) or type(pos) ~= "number" and not K.seen(pos) then return end
    return mark(game.light(type(pos) == "number" and (things[pos] and things[pos].id or pos) or at(pos, 0.9), radius, {color = color, strength = strength, seconds = seconds}), seconds, lights)
end

local function age(list)
    local n = #list
    for i = n, 1, -1 do if list[i][2] <= now then list[i] = list[#list] list[#list] = nil end end
end
function K.tick()
    now, bursts = game.time(), 0
    table.clear(eyes)
    for _, p in game.players() do local e = game.entity(p) if e then table.insert(eyes, e.pos) end end
    age(marks) age(lights)
    for id, t in things do
        local f = t.f
        if t.till <= now or (f and (f.gone or f.dead)) then
            K.drop(id)
        elseif f and f.pos and (f.pos ~= t.last or t.turn) then
            t.last = f.pos
            game.move(t.id, at(f.pos, t.y), t.turn and deg(f.yaw or 0) or nil)
        end
    end
end
function K.count() return count, #marks, #lights end
function K.now() return now end
return K
