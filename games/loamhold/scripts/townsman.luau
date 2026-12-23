-- Someone of a town. What they do is in town.luau; this gives them health.
-- world: none
local M = {}

function M.init(self)
    if type(game.prop(self.id, "max_hp")) ~= "number" then
        game.set_prop(self.id, "max_hp", 35)
    end
end

return M
