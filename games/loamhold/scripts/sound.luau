-- Every sound of the game goes through here, so that each player hears it as
-- loud as they set it: master, and under it music, effects and nature.
-- The engine has no volume of its own for a player. What it plays by itself
-- (footsteps, jumps, landings, hurt, impact) is silent in assets/sounds, and
-- played from here under another name: foot, touch, leap, pain.
-- world: none
local M = {}

M.USUAL = { me_master = 100, me_music = 60, me_effects = 100, me_nature = 100 }

local levels = {} -- player -> { music, effects, nature }, master already in them

function M.of(p)
    local l = levels[p]
    if not l then
        local function v(key)
            return (game.data(p, key) or M.USUAL[key]) / 100
        end
        local master = v("me_master")
        l = { music = master * v("me_music"), effects = master * v("me_effects"), nature = master * v("me_nature") }
        levels[p] = l
    end
    return l
end

-- For one player only.
function M.to(p, name, volume, kind)
    local v = (volume or 1) * M.of(p)[kind or "effects"]
    if v > 0.002 then
        game.sound_to(p, name, math.min(v, 4))
    end
end

local HEAR = 60
-- At a place, for everyone near it. Where players set it differently each
-- gets their own, weaker with the distance.
function M.at(name, pos, volume, material)
    local players = game.players()
    local first, same = nil, true
    for _, p in players do
        local v = M.of(p).effects
        first = first or v
        same = same and v == first
    end
    if not first then
        return
    elseif same then
        if first > 0 then
            game.sound(name, pos, math.min((volume or 1) * first, 4), material)
        end
        return
    end
    for _, p in players do
        local e = game.entity(p)
        if e then
            local k = 1
            if pos then
                local dx, dy, dz = e.pos.x - pos.x, e.pos.y - pos.y, e.pos.z - pos.z
                local d = math.sqrt(dx * dx + dy * dy + dz * dz)
                k = if d > HEAR then 0 else 1 / (1 + math.max(0, d - 2) / 4)
            end
            M.to(p, name, (volume or 1) * k)
        end
    end
end

---------------------------------------------------------------- feet

local WALK, RUN = 0.8, 1.3 -- metres to a step
local feet = {} -- player -> { walked, ground, vy }

local function under(pos)
    local hit = game.raycast({ x = pos.x, y = pos.y + 0.2, z = pos.z }, { x = 0, y = -1, z = 0 }, 0.6)
    return hit and hit.material
end

game.on("tick", function(dt)
    for _, p in game.players() do
        local m = not game.hidden(p) and game.motion(p)
        local e = m and game.entity(p)
        if e then
            local f = feet[p]
            if not f then
                f = { walked = 0, ground = true, vy = 0 }
                feet[p] = f
            end
            local v = m.velocity
            local speed = math.sqrt(v.x * v.x + v.z * v.z)
            if m.on_ground then
                local stride = if speed > 5.5 then RUN else WALK
                f.walked += speed * dt
                if speed < 0.3 then
                    f.walked = stride * 0.6
                elseif f.walked >= stride then
                    f.walked = 0
                    M.at("foot", e.pos, 0.5, under(e.pos))
                end
                if not f.ground and f.vy < -4 then
                    M.at("touch", e.pos, math.clamp((-f.vy - 3) / 10, 0.3, 1), under(e.pos))
                end
            elseif f.ground and v.y > 2 then
                M.at("leap", e.pos, 0.6, under(e.pos))
            end
            f.ground, f.vy = m.on_ground, v.y
        else
            feet[p] = nil
        end
    end
end)

-- Skeletons and others on two legs: their walk says when a foot comes down.
game.on("clip_event", function(id, name)
    if name ~= "step" then
        return
    end
    local e = game.entity(id)
    if e and not e.is_player then
        M.at("foot", e.pos, 0.6, under(e.pos))
    end
end)

---------------------------------------------------------------- music

local tune = {} -- player -> the piece that plays

-- One piece at a time, changed slowly. nil: silence.
function M.music(p, name)
    if tune[p] == name then
        return
    end
    tune[p] = name
    pcall(game.loop_to, p, "music", name, { volume = 0.5 * M.of(p).music, fade = 4 })
end

-- A level was moved.
function M.changed(p)
    levels[p] = nil
    if tune[p] then
        pcall(game.loop_to, p, "music", tune[p], { volume = 0.5 * M.of(p).music, fade = 0.2 })
    end
end

function M.forget(p)
    levels[p], feet[p], tune[p] = nil, nil, nil
end
game.on("leave", M.forget)

return M
