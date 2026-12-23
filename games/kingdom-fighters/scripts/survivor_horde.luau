-- world: none
-- The horde's own simple mind: straight at the nearest player over open ground, apart from its neighbours, as many
-- strike at a time as their AiProfile allows and the rest circle. Each monster thinks every fifth tick; no path searches, no looking for others.
local U = require("units")
local DB = require("db")
local K = require("training_kit")
local Horde = {cost = 0}
local list, tick_no = {}, 0
local EVERY = 5
local CELL = 1.6
local floor, sqrt = math.floor, math.sqrt
local AI, F

-- Takes a monster over from the ordinary AI.
function Horde.take(f)
    AI, F = K.part("ai"), K.part("fight")
    if f.brain and AI.remove then AI.remove(f) end
    local w = f.weapon
    local p = f.unit_data and DB.ref(f.unit_data.ai) or DB.get("ai/soldier_grunt")
    local moves = {}
    for _, m in {{"combo", w.light_attack, p.light_weight}, {"unique", w.unique or w.heavy_attack, p.heavy_weight}} do
        local a = DB.ref(m[2])
        if a then table.insert(moves, {m[1], a, math.max(m[3], 1), AI.reach_of and AI.reach_of(f, a) or a.reach}) end
    end
    f.horde = {p = p, moves = moves, cd = math.random(10, 60), side = math.random() < .5 and 1 or -1}
    table.insert(list, f)
end
function Horde.clear() list = {} end
function Horde.count() return #list end

local function pick(h)
    local total = 0
    for _, m in h.moves do total += m[3] end
    local r = math.random() * total
    for _, m in h.moves do r -= m[3] if r <= 0 then return m end end
    return h.moves[1]
end
function Horde.tick(run)
    local began = game.clock()
    tick_no += 1
    local cells, busy = {}, {}
    for i = #list, 1, -1 do
        local f = list[i]
        if f.dead or f.gone or F.of(f.id) ~= f then
            list[i] = list[#list]
            table.remove(list)
        else
            local key = floor(f.pos.x / CELL) * 8192 + floor(f.pos.z / CELL)
            local c = cells[key]
            if c then table.insert(c, f) else cells[key] = {f} end
            local h = f.horde
            if f.act and h.target then busy[h.target] = (busy[h.target] or 0) + 1 end
        end
    end
    for i, f in list do
        local h = f.horde
        if (tick_no + i) % EVERY == 0 and not f.act and not f.stun then
            local px, pz = f.pos.x, f.pos.z
            local best, bd
            for _, s in run.seats do
                local q = s.f
                if s.here and q and not q.dead and not q.hidden then
                    local x, z = q.pos.x - px, q.pos.z - pz
                    local d = x * x + z * z
                    if not bd or d < bd then best, bd = q, d end
                end
            end
            h.cd -= EVERY * 2
            h.target = best
            if best then
                local d = math.max(sqrt(bd), 0.01)
                local x, z = (best.pos.x - px) / d, (best.pos.z - pz) / d
                local gap = d * 40 - f.radius - best.radius
                local wx, wz = x, z
                local m = h.next or pick(h)
                h.next = m
                local ready = h.cd <= 0 and (busy[best] or 0) < h.p.max_attackers
                if ready and gap <= m[4] - 6 then
                    busy[best] = (busy[best] or 0) + 1
                    h.cd, h.next = math.random(h.p.attack_cooldown_min, h.p.attack_cooldown_max), nil
                    F.walk(f, 0, 0, 0)
                    F.press(f, m[1], {x = x, y = 0, z = z})
                    F.release(f, m[1])
                    continue
                elseif not ready then
                    -- Between its blows it keeps a step off; while others strike it waits farther out and circles.
                    local waits = h.cd <= 0
                    local keep = waits and h.p.wait_spacing or h.p.spacing
                    if gap < keep - h.p.spacing_tolerance then wx, wz = -x, -z
                    elseif gap <= keep + h.p.spacing_tolerance then if waits then wx, wz = -z * h.side, x * h.side else wx, wz = 0, 0 end end
                end
                -- Neighbours push it aside.
                local cx, cz = floor(px / CELL), floor(pz / CELL)
                local n = 0
                for ax = cx - 1, cx + 1 do
                    for az = cz - 1, cz + 1 do
                        for _, o in cells[ax * 8192 + az] or {} do
                            if o ~= f and n < 5 then
                                local ox, oz = px - o.pos.x, pz - o.pos.z
                                local near = (f.radius + o.radius) / 40 * 1.15
                                local dd = ox * ox + oz * oz
                                if dd < near * near then
                                    n += 1
                                    local q = sqrt(dd)
                                    if q < 0.05 then ox, oz, q = h.side, 0.3, 1 end
                                    local push = (near - q) / near * 1.6
                                    wx += ox / q * push
                                    wz += oz / q * push
                                end
                            end
                        end
                    end
                end
                local len = sqrt(wx * wx + wz * wz)
                if len > 1 then wx, wz = wx / len, wz / len end
                F.walk(f, wx, wz, 1)
            else F.walk(f, 0, 0, 0) end
        end
    end
    Horde.cost = Horde.cost * .95 + (game.clock() - began) * .05
end
return Horde
