-- Where a player aims. Through their own eyes that is where they look. From
-- behind (third person) the camera stands beside the head, so what is in the
-- middle of the screen is found first, and the body then aims at that.
-- Everything that hits, mines, places or casts asks here, never game.aim.
-- world: none
local M = {}

local HEIGHT, SIDE, FAR = 0.25, 0.7, 4 -- the camera: above the eyes, to the right, behind
local REACH = 5
local LINE = { "#ffffffb0", "#ffd76ae0" }

local behind = {} -- player -> where their camera stands, while they play in third person

-- Bodies that are not a person's size: how far behind, above the eyes, to the right.
local USUAL = { far = FAR, up = HEIGHT, side = SIDE }
local FIT = {
    bear = { far = 4.8, up = 0, side = 0.95 }, cat = { far = 3.8, up = -0.5, side = 0.65 }, wolf = { far = 3.8, up = -0.45, side = 0.7 },
    suit_morel_giant = { far = 9, up = 1.2, side = 1.6 }, suit_morel_small = { far = 3, up = -0.5, side = 0.5 },
}

-- The camera of a player: what game.set_camera takes.
function M.camera(p, third, fov, rig)
    local fit = FIT[rig or ""] or USUAL
    behind[p] = if third then fit else nil
    if third then
        return { view = "third", distance = fit.far, height = fit.up, side = fit.side, fov = fov, hide_within = 1.7 }
    end
    return { view = "first", fov = fov }
end

-- The engine's outline of the block in view, or ours (see below).
function M.cursor(p)
    if behind[p] then
        game.block_cursor(p, nil)
    else
        M.outline(p, nil)
        game.block_cursor(p, 1, REACH)
    end
end

function M.third(p)
    return behind[p] ~= nil
end

-- The menus and the view from above have a camera of their own.
function M.off(p)
    behind[p] = nil
    M.outline(p, nil)
end

-- From where they look to where they aim. skip: who the line passes through.
function M.fix(p, dir, eye, skip)
    local b = behind[p]
    if not b or not dir then
        return dir, eye
    end
    local flat = math.sqrt(dir.x * dir.x + dir.z * dir.z)
    if flat < 0.02 then
        return dir, eye
    end
    local rx, rz = -dir.z / flat, dir.x / flat
    local side, up, back_off = b.side, b.up, b.far
    -- a wall behind or beside pulls the camera in, and the line with it
    local back = { x = rx * side - dir.x * back_off, y = up - dir.y * back_off, z = rz * side - dir.z * back_off }
    local long = math.sqrt(back.x * back.x + back.y * back.y + back.z * back.z)
    local wall = game.raycast(eye, { x = back.x / long, y = back.y / long, z = back.z / long }, long)
    local k = if wall then math.max(0, wall.distance - 0.15) / long else 1
    local from = { x = eye.x + rx * side * k, y = eye.y + up * k, z = eye.z + rz * side * k }
    local hit = game.hit_scan(from, dir, 60, skip or p)
    local far = if hit then hit.distance else 60
    local x, y, z = from.x + dir.x * far - eye.x, from.y + dir.y * far - eye.y, from.z + dir.z * far - eye.z
    local l = math.sqrt(x * x + y * y + z * z)
    if l < 0.05 then
        return dir, eye
    end
    -- (never sideways or back, when something is right at the shoulder)
    if (x * dir.x + y * dir.y + z * dir.z) / l < 0.35 then
        return dir, eye
    end
    return { x = x / l, y = y / l, z = z / l }, eye
end

function M.of(p, skip)
    local dir, eye = game.aim(p)
    return M.fix(p, dir, eye, skip)
end

---------------------------------------------------------------- the block in view

-- The engine's own outline goes by the eyes, so in third person this one
-- stands in for it: the side of the block, and how far it is mined.
local shown = {}

function M.outline(p, hit, done)
    local s = shown[p]
    if not hit then
        if s then
            for _, id in s.lines do
                game.unmark(id)
            end
            shown[p] = nil
        end
        return
    end
    local n = hit.normal
    local c = { x = math.floor(hit.point.x - n.x * 0.5) + 0.5, y = math.floor(hit.point.y - n.y * 0.5) + 0.5, z = math.floor(hit.point.z - n.z * 0.5) + 0.5 }
    local step = math.floor((done or 0) * 8)
    local key = string.format("%d,%d,%d,%d,%d,%d,%d", c.x, c.y, c.z, math.floor(n.x + 0.5), math.floor(n.y + 0.5), math.floor(n.z + 0.5), step)
    if s and s.key == key then
        return
    end
    M.outline(p, nil)
    -- two directions along that side
    local u = if math.abs(n.y) > 0.5 then { x = 1, y = 0, z = 0 } else { x = -n.z, y = 0, z = n.x }
    local v = if math.abs(n.y) > 0.5 then { x = 0, y = 0, z = 1 } else { x = 0, y = 1, z = 0 }
    local lines = {}
    local function square(half, colour, size)
        local at = {}
        for i, q in { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } } do
            at[i] = {
                x = c.x + n.x * 0.515 + (u.x * q[1] + v.x * q[2]) * half,
                y = c.y + n.y * 0.515 + (u.y * q[1] + v.y * q[2]) * half,
                z = c.z + n.z * 0.515 + (u.z * q[1] + v.z * q[2]) * half,
            }
        end
        for i = 1, 4 do
            table.insert(lines, game.beam(at[i], at[i % 4 + 1], { color = colour, size = size, seconds = 0, player = p }))
        end
    end
    square(0.5, LINE[1], 2)
    if step > 0 then
        square(0.5 * step / 8, LINE[2], 4)
    end
    shown[p] = { key = key, lines = lines }
end

M.REACH = REACH

function M.forget(p)
    M.outline(p, nil)
    behind[p] = nil
end

return M
