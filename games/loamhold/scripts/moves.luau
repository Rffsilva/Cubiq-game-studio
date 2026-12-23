-- How bodies move when they act: the clips written in Kata (assets/motions),
-- played for everyone to see. The player's own first-person arm is
-- game.swing. A clip moves the whole body, so each one has a second version
-- (_go) on running legs, for acting on the move.
-- world: none
local M = {}

-- Seconds each clip lasts.
local LENGTH = {
    slash = 0.55, slash_back = 0.55, thrust = 0.5, twin = 0.55, smash = 0.75, staff = 0.5, spin = 1, cast = 0.6, call = 0.95,
    slam = 0.85, shoot = 0.6, palms = 0.8, use = 0.4, eat = 0.3, attack = 0.6,
}
local BOSS = { attack = 0.95, slam = 0.95, doom = 3, throw = 1, roar = 1.7 }
local STILL = { slam = true, spin = true } -- no version on running legs
local PERSON = { player = true, person_dark = true }
-- What a suit does for a move it has no clip of its own for.
local SUIT = { slash = "slash", use = "use", cast = "cast", smash = "smash", slam = "slam", thrust = "slash", twin = "slash", call = "cast" }

local turn, last = {}, {}

-- Everyone's speed over the ground, for which legs to use.
game.every(0.1, function()
    for _, p in game.players() do
        local e = game.entity(p)
        if e then
            local was = last[p]
            local dx, dz = if was then e.pos.x - was.x else 0, if was then e.pos.z - was.z else 0
            last[p] = { x = e.pos.x, z = e.pos.z, speed = math.sqrt(dx * dx + dz * dz) * 10 }
        end
    end
end)

-- Clips waiting to start, a few each tick: a crowd striking at once is
-- spread over some ticks.
local queue, first, final = {}, 1, 0

-- Play a clip once and go back to standing, walking or running.
local function once(id, clip, seconds)
    local n = (turn[id] or 0) + 1
    turn[id] = n
    final += 1
    queue[final] = { id = id, clip = clip, seconds = seconds, n = n }
end

local PER_TICK = 8
game.every(0.03, function()
    local left = PER_TICK
    while first <= final and left > 0 do
        local q = queue[first]
        queue[first] = nil
        first += 1
        local id, n = q.id, q.n
        if turn[id] == n and game.entity(id) then -- not replaced by a newer move
            if pcall(game.play, id, q.clip) then
                game.after(q.seconds, function()
                    if turn[id] == n then
                        turn[id] = nil
                        if game.entity(id) then
                            pcall(game.play, id, nil)
                        end
                    end
                end)
            end
            left -= 1
        end
    end
end)

-- A player acts. In an animal's shape only the claws strike.
function M.act(p, name)
    local e = game.entity(p)
    if not e or not name then
        return
    end
    local moving = last[p] ~= nil and last[p].speed > 1.2
    if PERSON[e.rig or "player"] then
        once(p, if moving and not STILL[name] then name .. "_go" else name, LENGTH[name])
    elseif string.sub(e.rig, 1, 5) == "suit_" then
        if SUIT[name] and not moving then
            once(p, SUIT[name], LENGTH[SUIT[name]])
        end
    elseif not moving then
        once(p, "attack", 0.5)
    end
end

-- The arm the player sees, and the body everyone else sees.
function M.swing(p, name)
    game.swing(p)
    M.act(p, name or "use")
end

-- Anyone else: a foe, a friend, a boss.
function M.foe(id, name)
    local e = game.entity(id)
    if e then
        local boss = e.kind == "boss" or e.rig == "treant"
        once(id, name, (if boss then BOSS else LENGTH)[name] or 0.6)
    end
end

function M.forget(p)
    turn[p], last[p] = nil, nil
end

return M
