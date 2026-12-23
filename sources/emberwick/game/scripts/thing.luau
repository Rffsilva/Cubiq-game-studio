-- Anything a player can use with E: a lamp, a chest, a sign, a person.
-- world: none
local Thing = {}
function Thing.interact(self, player) require("things").use(self.id, player) end
return Thing
