-- world: none
-- The original counts in pixels and 60 ticks a second; the world in metres and 30.
local U = {PX = 1 / 40}
function U.m(px) return px / 40 end
function U.t(ticks60) return math.max(0, math.ceil(ticks60 / 2)) end
function U.s(ticks60) return ticks60 / 60 end
function U.dir(yaw) return {x = math.cos(yaw), y = 0, z = math.sin(yaw)} end
function U.yaw(d) return math.atan2(d.z, d.x) end
function U.dist(a, b) local x, z = a.x - b.x, a.z - b.z return math.sqrt(x * x + z * z) end
function U.lerp(a, b, t) return a + (b - a) * t end
function U.clamp(v, lo, hi) return v < lo and lo or v > hi and hi or v end
-- Whole numbers the way the original divides them: towards zero.
function U.div(a, b) local q = a / b return q < 0 and math.ceil(q) or math.floor(q) end
-- The first n bytes of a text, never half a letter.
function U.head(text, n)
    text = string.sub(text, 1, n)
    while #text > 0 and not utf8.len(text) do text = string.sub(text, 1, -2) end
    return text
end
return U
