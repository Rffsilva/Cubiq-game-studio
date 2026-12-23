-- How the characters look: voxel, or smooth where the game holds a smooth twin of a rig
-- ("wick" and "wick_smooth"). tools/smooth writes the twins and their list, smooth_rigs;
-- it is empty in the plain game, and then the menu offers no choice.
-- world: none
local twins = require("smooth_rigs")
local L = {smooth = false, can = next(twins) ~= nil}
function L.rig(name) return if L.smooth and twins[name] then name .. "_smooth" else name end
function L.show(p)
    game.ui_set(p, "look_on", L.can or nil)
    game.ui_set(p, "look", if L.smooth then "Smooth" else "Voxel")
end
function L.set(smooth)      -- everybody in the world changes, whoever asked
    L.smooth = smooth and L.can
    for _, id in game.entities() do
        local e = game.entity(id)
        local base = e and e.rig and string.gsub(e.rig, "_smooth$", "")
        if base and twins[base] and L.rig(base) ~= e.rig then
            game.rig(id, L.rig(base))
            if e.clip then game.play(id, e.clip) end      -- a new rig forgets what it was doing
        end
    end
    if L.changed then L.changed() end
    for _, p in game.players() do game.set_data(p, "smooth", L.smooth or nil) L.show(p) end
end
function L.join(p) if game.data(p, "smooth") and not L.smooth then L.set(true) end L.show(p) end
return L
