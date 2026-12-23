-- world: none
-- The view from above. The engine pulls a camera in before whatever solid stands between it and the player, so here it
-- climbs instead: as steep as it takes to look over a roof or a wall, and back down once the way is free again.
--   Cam.usual(p): the game's own view (from the start); Cam.free(p): somebody else sets it for now; Cam.far(p, metres)
local Cam = {}
local PITCH, STEEP, STEP, FAR, EYE = -52, -86, 6, 13, 2.02          -- EYE: where the engine's ray starts, height and all
local on, beat = {}, 0
local function set(p, c)
    game.set_camera({view = "third", distance = c.far, height = 0.4, pitch = c.pitch, yaw = -90, hide_within = 0}, p)
end
function Cam.usual(p) on[p] = on[p] or {far = FAR} on[p].pitch, on[p].goal, on[p].wait = PITCH, PITCH, 0 set(p, on[p]) end
function Cam.free(p) if on[p] then on[p].away = true end end
function Cam.back(p) if on[p] then on[p].away = nil end Cam.usual(p) end
function Cam.far(p, m) if on[p] and on[p].far ~= m then on[p].far = m set(p, on[p]) end end
-- How far one sees from the eyes towards a camera at that pitch.
local function open(pos, pitch, far)
    local a = math.rad(-pitch)
    local dir = {x = 0, y = math.sin(a), z = math.cos(a)}
    local least = far
    for k = -1, 1, 2 do
        local hit = game.raycast({x = pos.x + k * 0.22, y = pos.y + EYE, z = pos.z}, dir, far + 0.3)
        if hit then least = math.min(least, hit.distance) end
    end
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
function Cam.join(p) Cam.usual(p) end
function Cam.leave(p) on[p] = nil end
function Cam.tick()
    beat += 1
    for p, c in on do
        local e = not c.away and game.entity(p)
        if e then
            if (beat + p) % 3 == 0 then
                local g = goal(e.pos, c.far)
                -- up at once, down only when it has been free for a while: no nodding between two lamps
                if g <= c.goal then c.goal, c.wait = g, 0 else c.wait += 1 if c.wait > 5 then c.goal, c.wait = g, 0 end end
            end
            local d = c.goal - c.pitch
            if math.abs(d) > 0.05 then
                c.pitch += math.abs(d) < 0.4 and d or math.clamp(d * 0.22, -5, 2.2)
                set(p, c)
            end
        end
    end
end
return Cam
