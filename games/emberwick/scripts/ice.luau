-- The tide flame's ice: a road frozen over black water that melts again.
-- world: none
local U = require("util")
local I = {cells = {}, life = 9, long = 6.5, wide = 2.0}
local CELL = 0.5
local LIQUID = {water = true, night_water = true}
local function key(i, k, s) return i .. "," .. k .. "," .. math.floor(s * 16 + 0.5) end
-- the surface of the water at x, z near height y, or nil
local function surface(x, y, z)
    local hit = game.raycast({x, y + 1.4, z}, {0, -1, 0}, 3.6)
    if hit and (LIQUID[hit.material] or hit.material == "ice_melt") then return hit.point.y, hit.material end
end
function I.is_ice(pos)
    return game.voxel({pos.x, pos.y - 0.1, pos.z}) == "ice_melt"
end
-- freeze a strip ahead of `pos` in direction yaw; returns how many squares froze or stayed frozen
function I.freeze(pos, yaw)
    local start
    for f = 0.2, 5.2, 0.35 do
        local x, z = U.turned(yaw, f, 0)
        if surface(pos.x + x, pos.y, pos.z + z) then start = f break end
    end
    if not start then return 0 end
    start = math.max(0, start - 0.6)
    local now, seen, count = U.now(), {}, 0
    for f = start, start + I.long, CELL * 0.7 do
        local batch = {}
        for r = -I.wide / 2, I.wide / 2, CELL * 0.7 do
            local x, z = U.turned(yaw, f, r)
            x += pos.x z += pos.z
            local i, k = math.floor(x / CELL), math.floor(z / CELL)
            if not seen[i .. "," .. k] then
                seen[i .. "," .. k] = true
                local s, m = surface((i + 0.5) * CELL, pos.y, (k + 0.5) * CELL)
                if s then
                    s = math.floor(s * 16 + 0.5) / 16
                    local q = key(i, k, s)
                    local c = I.cells[q]
                    count += 1
                    if c then c.at = now + I.life c.warned = nil
                    elseif m ~= "ice_melt" then
                        c = {min = {i * CELL, s - 0.3125, k * CELL}, max = {(i + 1) * CELL, s, (k + 1) * CELL}, water = m, at = now + I.life + (f - start) * 0.06}
                        I.cells[q] = c
                        table.insert(batch, {min = c.min, max = c.max, material = "ice_melt"})
                    end
                end
            end
        end
        if #batch > 0 then game.after((f - start) * 0.05, function() game.edits(batch) end) end
    end
    return count
end
function I.melt_all()
    local back = {}
    for q, c in I.cells do table.insert(back, {min = c.min, max = c.max, material = c.water}) I.cells[q] = nil end
    if #back > 0 then game.edits(back) end
end
local last = 0
game.every(0.3, function()
    local now, back, warn = U.now(), {}, nil
    for q, c in I.cells do
        if now > c.at then
            table.insert(back, {min = c.min, max = c.max, material = c.water})
            I.cells[q] = nil
            if #back >= 200 then break end
        elseif now > c.at - 2 and not c.warned then c.warned = true warn = c end
    end
    if #back > 0 then game.edits(back) end
    if warn and now - last > 1 then last = now game.sound("ice_crack", U.v(warn.max), 0.8) end
end)
return I
