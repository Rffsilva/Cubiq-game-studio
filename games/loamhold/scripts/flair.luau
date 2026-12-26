-- Drawn light over the small cubes: what a spell or a boss's blow looks like
-- when it lands. Called with the names of our own cube effects (assets/effects);
-- the drawn ones are in assets/flares, coloured by school.
-- world: none

local M = {}

local COLOR = {
    blood = "#e0443a", steel = "#dfe8f2", holy = "#ffd45a", frost = "#8fdcff", shadow = "#8a4fd0", fire = "#ff8a14", storm = "#58b4ff",
    nature = "#6fd04a", jade = "#3fd8a0", arcane = "#c070ff", fel = "#9cff3a", earth = "#ffb84a", bone = "#e8dcc0",
}
local BURST = { blood = "lh_cut", steel = "lh_cut", fire = "lh_fire", frost = "lh_frost", earth = "lh_slam" } -- others: lh_burst
local PER_TICK = 6 -- a crowd struck at once does not fill the screen
local WARN = { [1.8] = "lh_warn_18", [2] = "lh_warn_20", [2.2] = "lh_warn_22", [2.5] = "lh_warn_25", [2.6] = "lh_warn_26", [5] = "lh_warn_50" }

local tick, used = -1, 0
local function draw(name, where, opts)
    if game.tick() ~= tick then
        tick, used = game.tick(), 0
    end
    if used < PER_TICK then
        used += 1
        game.flare(name, where, opts)
    end
end

-- As game.effect, and a drawn burst with it when the effect is one.
function M.effect(name, pos, dir, material)
    game.effect(name, pos, dir, material)
    if name == "explosion" then
        draw("lh_boom", pos)
        return
    elseif name == "heal_aura" or name == "holy_aura" then
        draw("lh_heal", pos, { color = if name == "holy_aura" then COLOR.holy else nil })
        return
    end
    local school, what = string.match(name, "^(%a+)_(%a+)$")
    if what == "burst" and COLOR[school] then
        draw(BURST[school] or "lh_burst", pos, { color = COLOR[school] })
    end
end

-- A pick on something hard: dir is the way the struck face looks.
function M.spark(point, dir)
    draw("lh_spark", point, { dir = dir })
end

-- How far a spell reaches, over the ground.
function M.wave(name, pos, radius)
    local color = COLOR[string.match(name, "^(%a+)_") or ""]
    if color and radius >= 2 then
        draw("lh_wave", pos, { color = color, scale = radius })
    end
end

-- From a hand to a foe. Says whether it drew one.
function M.beam(name, from, to)
    local school = string.match(name, "^(%a+)_trail$")
    if not school or not COLOR[school] or school == "steel" then
        return false
    end
    draw(if school == "storm" then "lh_bolt" else "lh_beam", from, { target = to, color = COLOR[school] })
    return true
end

-- A warned circle fills up; it is full when the blow lands.
function M.warn(at, radius, seconds, color)
    local name = WARN[seconds]
    if name then
        game.flare(name, at, { color = color, scale = radius })
    end
end

return M
