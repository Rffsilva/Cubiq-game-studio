-- world: none
local U = {}

function U.v(x, y, z) return { x = x, y = y, z = z } end
function U.dist(a, b) return math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2 + (a.z - b.z) ^ 2) end
function U.flat(a, b) return math.sqrt((a.x - b.x) ^ 2 + (a.z - b.z) ^ 2) end
function U.yaw(dx, dz) return math.deg(math.atan2(dz, dx)) end
function U.ahead(pos, yaw, d) local r = math.rad(yaw) return { x = pos.x + math.cos(r) * d, y = pos.y, z = pos.z + math.sin(r) * d } end
function U.clamp(x, a, b) return math.max(a, math.min(b, x)) end
function U.pick(t) return #t > 0 and t[game.random(#t)] or nil end
function U.between(a, b) return a + (b - a) * game.random() end
-- Turn from one angle towards another by at most `step` degrees
function U.turn(a, b, step) local d = (b - a + 540) % 360 - 180 return a + U.clamp(d, -step, step) end

-- The world's own clock. While a cat focuses the world's `rate` is below 1: everything that is not the cat
-- counts its time with U.now() and gets dt * U.rate, so it slows down and the cat does not.
U.rate, U.clock = 1, 0
function U.now() return U.clock end

return U
