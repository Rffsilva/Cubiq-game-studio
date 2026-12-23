-- One of five that keep the beat: see parts.
local Parts = require("parts")
game.on("tick", function(dt) Parts.beat(2, dt) end)
