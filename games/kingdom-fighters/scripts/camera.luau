-- world: none
-- The view from above. The engine pulls a camera in before whatever solid stands between it and the player, so here it
-- climbs instead: as steep as it takes to look over a roof or a wall, and back down once the way is free again.
--   Cam.usual(p): the game's own view (from the start); Cam.free(p): somebody else sets it for now; Cam.far(p, metres)
--   Cam.wide(p, metres): that much further away, on top of the player's own distance, reached step by step (a field boss, a god); 0 or nil: back
local Cam = {}
local PITCH, STEEP, STEP, FAR, EYE, UP, HIP = -52, -86, 6, 13, 1.62, 0.4, 1.2   -- the engine looks from EYE to a camera UP metres higher than its pitch says
local on, beat = {}, 0
local function set(p, c)
    local k = c.punch or 0
    game.set_camera({view = "third", distance = (c.far + (c.more or 0)) * (1 - 0.012 * k), height = UP, pitch = c.pitch, yaw = -90, hide_within = 0, tilt = k * 0.16 * (c.side or 1)}, p)
end
function Cam.usual(p) on[p] = on[p] or {far = FAR} on[p].pitch, on[p].goal, on[p].wait = PITCH, PITCH, 0 set(p, on[p]) end
function Cam.free(p) if on[p] then on[p].away = true end end
function Cam.back(p) if on[p] then on[p].away = nil end Cam.usual(p) end
function Cam.far(p, m) if on[p] and on[p].far ~= m then on[p].far = m set(p, on[p]) end end
function Cam.wide(p, m) if on[p] then on[p].wide = m or 0 end end
-- How far one sees towards a camera at that pitch: past both sides of the head, and from the hip (a parapet may hide all but the hat).
local function open(pos, pitch, far)
    local a = math.rad(-pitch)
    local y, z = far * math.sin(a) + UP, far * math.cos(a)
    local long = math.sqrt(y * y + z * z)
    local dir = {x = 0, y = y / long, z = z / long}
    local least = far
    -- the engine moves a box of 0.3 m along: its lower edge meets things first
    for k = -1, 1 do
        local hit = game.raycast({x = pos.x + k * 0.2, y = pos.y + EYE - 0.2 * dir.z, z = pos.z + 0.2 * dir.y}, dir, long + 0.3)
        if hit then least = math.min(least, hit.distance) end
    end
    local hip = least >= far and pitch > -68 and game.raycast({x = pos.x, y = pos.y + HIP, z = pos.z}, dir, far)
    if hip and hip.distance > 1 then least = math.min(least, hip.distance + EYE - HIP) end
    return least
end
local function goal(pos, far)
    local best, most = PITCH, -1
    for pitch = PITCH, STEEP, -STEP do
        local d = open(pos, pitch, far)
        if d >= far then return pitch end
        if d > most + 1 then best, most = pitch, d end
    end
    return best
end
-- A heavy blow (3 a Special, 4 a Super or a boss's hit, 5 a big Super): a step nearer and a slight lean, gone in a fifth of a second.
function Cam.punch(p, k)
    local c = on[p]
    if not c or c.away or (c.punch or 0) >= k or beat < (c.calm or 0) then return end
    c.punch, c.side, c.calm = k, beat % 2 == 0 and 1 or -1, beat + 8
    set(p, c)
end
function Cam.join(p) Cam.usual(p) end
function Cam.leave(p) on[p] = nil end
function Cam.tick()
    beat += 1
    for p, c in on do
        local e = not c.away and game.entity(p)
        if e then
            if (beat + p) % 3 == 0 then
                local g = goal(e.pos, c.far + (c.more or 0))
                -- up at once, down only when it has been free for a while: no nodding between two lamps
                if g <= c.goal then c.goal, c.wait = g, 0 else c.wait += 1 if c.wait > 5 then c.goal, c.wait = g, 0 end end
            end
            local d = c.goal - c.pitch
            local moved = c.punch ~= nil
            if moved then c.punch, c.side = c.punch > 0.5 and c.punch * 0.55 or nil, -c.side end
            if math.abs(d) > 0.05 then
                c.pitch += math.abs(d) < 0.4 and d or math.clamp(d * 0.22, -5, 2.2)
                moved = true
            end
            local more = (c.wide or 0) - (c.more or 0)
            if more ~= 0 then c.more, moved = (c.more or 0) + math.clamp(more, -0.15, 0.15), true end
            if moved then set(p, c) end
        end
    end
end
return Cam
