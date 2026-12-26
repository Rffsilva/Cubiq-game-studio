-- world: none
local M = { LIST = { { id = "wayfarer", name = "Wayfarer", about = "", rig = "player" } }, BY_ID = {} }
M.BY_ID.wayfarer = M.LIST[1]
function M.rig_of() return "player" end
function M.is_person(r) return r == "player" or r == "person_dark" end
return M
