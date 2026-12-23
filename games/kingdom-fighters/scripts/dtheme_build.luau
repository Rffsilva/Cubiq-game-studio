-- world: none
-- Turns a generated floor into voxels: a list of stamps and boxes, made at once and placed over a few ticks.
-- Tiles are 1.6 m = 25.6 voxels; pieces are drawn a little wide and their low corner is put on the nearest voxel.
local Gen = require("dgen")
local SIZE = require("dtheme_sizes")
local Build = {}
local W, H, V = Gen.W, Gen.H, 1 / 16
local OVER = 34    -- voxels: over the heads
local floor, max, min = math.floor, math.max, math.min
local function vox(t) return floor(25.6 * t + 0.5) end
-- A fixed number 0..1 for a tile and a purpose: the same seed looks the same for everyone.
local function hash(seed, x, y, k)
    local h = bit32.bxor((x * 73856093) % 4294967296, (y * 19349663) % 4294967296, (seed * 83492791) % 4294967296, (k or 0) * 2654435)
    h = bit32.bxor(h, bit32.rshift(h, 13)) % 65536 * 40503 % 4294967296
    return bit32.bxor(h, bit32.rshift(h, 7)) % 10007 / 10007
end
Build.hash = hash

-- (cx, cz) = the middle of the drawn box in voxels from the floor's corner, y its bottom in voxels, turn 0/90/180/270.
local function put(ops, name, cx, cz, y, turn)
    local s = SIZE[name]
    if not s then return end
    local mx, mz = s[4], s[6]
    if turn == 90 then mx, mz = -mz, mx elseif turn == 180 then mx, mz = -mx, -mz elseif turn == 270 then mx, mz = mz, -mx end
    table.insert(ops, {"dg_" .. name, cx + mx, (y or 0) + s[5], cz + mz, turn or 0})
end
Build.put = put
-- A plan is made inside a coroutine: after 12 ms it goes on in the next tick.
local till = 0
local function rest_until() till = game.time_left() - 12 end
local function breathe() if game.time_left() < till then coroutine.yield() rest_until() end end

local SOFT = {candles = true, bone_pile = true, grv_shrooms = true, dra_gold_2 = true}    -- low enough to walk over
-- Everything a floor is made of (call it in a coroutine). Returns {ops, solid = {[y * W + x + 1] = true}, breakables = {{room, x, z, model}}, gate = {x, z, turn, low, out}, fires = {{x, y, z}}}.
function Build.plan(map, th)
    rest_until()
    local P, seed = th.prefix, map.seed + map.level * 1000
    local ops, base = {}, floor((th.base or -0.375) * 16)
    local fires = {}    -- what burns: {x, y, z} in metres from the corner
    local function burns(x, z, y) table.insert(fires, {x = x * V, y = y, z = z * V}) end
    local function isf(x, y) return Gen.is_floor(map, x, y) end
    local function key(x, y) return y * W + x end
    -- the ground outside, sixteen metre patches
    for i = -1, 9 do for k = -1, 6 do
        put(ops, P .. "out", i * 256 + 104, k * 256 + 60, base, floor(hash(seed, i, k, 1) * 4) * 90)
    end end
    -- what carries a floor that hangs over a drop
    if th.under then
        local list = {}
        local function carry(r)
            table.insert(list, {min = {x = vox(r.x - 1) * V, y = base * V, z = vox(r.y - 1) * V}, max = {x = vox(r.x + r.w + 1) * V, y = -4 * V, z = vox(r.y + r.h + 1) * V}, material = th.under})
        end
        for _, r in map.rooms do carry(r.rect) end
        for _, c in map.corridors do for _, r in c.rects do carry(r) end end
        table.insert(ops, {edits = list})
    end
    -- tiles something stands on or happens on
    local taken, room_of = {}, {}
    for _, r in map.rooms do for y = r.rect.y, r.rect.y + r.rect.h - 1 do for x = r.rect.x, r.rect.x + r.rect.w - 1 do room_of[key(x, y)] = r end end end
    local laid, doors = {}, {}
    for _, f in map.features do
        taken[key(f.tile.x, f.tile.y)] = f.kind
        if f.kind == "spikes" then
            put(ops, P .. "spikefloor", vox(f.tile.x) + 13, vox(f.tile.y) + 13, -4, 0)
            laid[key(f.tile.x, f.tile.y)] = true
        elseif f.kind == "spring" then
            for dy = -1, 1 do for dx = -1, 1 do taken[key(f.tile.x + dx, f.tile.y + dy)] = "spring" end end
        elseif f.kind == "chest" then
            for dy = -1, 1 do for dx = -1, 1 do taken[key(f.tile.x + dx, f.tile.y + dy)] = "chest" end end
        end
    end
    for _, s in map.spawns do taken[key(s.tile.x, s.tile.y)] = "spawn" end
    for _, t in map.start_tiles do taken[key(t.x, t.y)] = "start" end
    for _, c in map.corridors do
        for _, d in {c.door_a, c.door_b} do
            table.insert(doors, d)
            local g = Gen.grow(d, 1)
            for y = g.y, g.y + g.h - 1 do for x = g.x, g.x + g.w - 1 do taken[key(x, y)] = "door" end end
        end
    end
    -- the floor, the largest pieces first
    for _, n in {4, 3, 2, 1} do
        for y = 0, H - n do breathe() for x = 0, W - n do
            if map.floor[key(x, y) + 1] == 1 and not laid[key(x, y)] then
                local room, ok = room_of[key(x, y)], true
                if not room and (n == 4 or n == 2) then ok = false end
                for dy = 0, n - 1 do
                    if not ok then break end
                    for dx = 0, n - 1 do
                        local k = key(x + dx, y + dy)
                        if map.floor[k + 1] ~= 1 or laid[k] or room_of[k] ~= room then ok = false break end
                    end
                end
                if ok then
                    for dy = 0, n - 1 do for dx = 0, n - 1 do laid[key(x + dx, y + dy)] = true end end
                    local w = math.ceil(25.6 * n)
                    local h = hash(seed, x, y, 2)
                    put(ops, P .. (room and "f" or "c") .. n .. "_" .. (h < 0.5 and 1 or 2), vox(x) + w / 2, vox(y) + w / 2, -4, th.turn_floor ~= false and floor(h * 97) % 4 * 90 or 0)
                end
            end
        end end
    end
    -- the gate in the far wall of the last room
    local last = map.rooms[map.chest_room + 1].rect
    local mid, far, gate, in_gate = Gen.center(last), map.far, nil, {}
    local low = far.y > 0
    if far.x == 0 then
        local wy = low and last.y + last.h or last.y - 1
        for x = mid.x - 2, mid.x + 2 do in_gate[key(x, wy)] = true end
        gate = {x = vox(mid.x) + 13, z = low and vox(wy) + 13 or vox(wy) + 11, turn = low and 180 or 0}
    else
        local wx = far.x > 0 and last.x + last.w or last.x - 1
        for y = mid.y - 2, mid.y + 2 do in_gate[key(wx, y)] = true end
        gate = {x = far.x > 0 and vox(wx) + 15 or vox(wx) + 11, z = vox(mid.y) + 13, turn = far.x > 0 and 90 or 270}
    end
    gate.low, gate.out = low, far
    put(ops, low and "gate_low" or "gate", gate.x, gate.z, 0, gate.turn)
    -- walls: every tile that touches the floor; the ones south of a floor are low so that nobody hides behind them
    local tall, torches = {}, {}
    for y = 0, H - 1 do breathe() for x = 0, W - 1 do
        if map.floor[key(x, y) + 1] ~= 1 and not in_gate[key(x, y)] then
            local n, s, e, w = isf(x, y - 1), isf(x, y + 1), isf(x + 1, y), isf(x - 1, y)
            local ne, nw = isf(x + 1, y - 1), isf(x - 1, y - 1)
            if n or s or e or w or ne or nw or isf(x + 1, y + 1) or isf(x - 1, y + 1) then
                local short = n or ((ne or nw) and not (e or w))
                local h, v, turn = hash(seed, x, y, 3), 1, 0
                if th.fence then
                    v = (n or s) and not (e or w) and 1 or (e or w) and not (n or s) and 2 or 3
                else
                    v = h < 0.5 and 1 or 2
                    turn = floor(h * 89) % 4 * 90
                    if s and not short and h > 0.8 then v, turn = 3, 0 end
                end
                put(ops, P .. (short and "l" or "w") .. v, vox(x) + 13, vox(y) + 13, 0, turn)
                if not short then tall[key(x, y)] = v end
                if th.cliff and short then put(ops, P .. "cliff", vox(x) + 13, vox(y) + 13, -112, 0) end
            end
        end
    end end
    -- posts with a light beside every doorway
    for _, d in doors do
        local a, b
        if d.w > d.h then a, b = {d.x - 1, d.y}, {d.x + d.w, d.y} else a, b = {d.x, d.y - 1}, {d.x, d.y + d.h} end
        for _, t in {a, b} do
            if not isf(t[1], t[2]) and not in_gate[key(t[1], t[2])] then
                local short = isf(t[1], t[2] - 1)
                put(ops, P .. (short and "post_low" or "post"), vox(t[1]) + 13, vox(t[2]) + 13, 0, 0)
                burns(vox(t[1]) + 13, vox(t[2]) + 13, short and 1.7 or 3.2)
                tall[key(t[1], t[2])] = nil
            end
        end
    end
    -- what hangs on the walls that look south
    for y = 0, H - 2 do
        local run = 0
        for x = 0, W - 1 do
            local v = tall[key(x, y)]
            if v and v ~= 3 and isf(x, y + 1) then
                run += 1
                local room = room_of[key(x, y + 1)]
                local kind, h = room and room.kind or "corridor", hash(seed, x, y, 4)
                local name
                if run % 4 == 2 and th.sconce then name = th.sconce
                elseif run % 2 == 0 then
                    for _, d in th.wall do
                        if (not d.rooms or d.rooms[kind]) and h < d.share then name = d[1] break end
                        h -= d.share
                    end
                end
                -- Nothing at a fighter's height sticks out, or whoever walks along the wall gets caught: cloth and carvings
                -- lie flush in it, lights hang above the heads.
                if name then
                    local q = SIZE[name]
                    if name == th.sconce then burns(vox(x) + 13, vox(y + 1) + 12, 2.6) end
                    if name ~= th.sconce then put(ops, name, vox(x) + 13, vox(y + 1) - q[6] - q[3] / 2, 0, 0)
                    elseif q[5] > 0 then put(ops, name, vox(x) + 13, vox(y + 1) + q[8] / 2, max(OVER - q[5] - q[2] // 3, 0), 0)
                    else put(ops, name, vox(x) + 13, vox(y) + 13, 10, 0) end    -- a lantern on its pole stands in the fence
                end
            else run = 0 end
        end
    end
    -- rooms: a rug, things along the walls, things in the corners, stains and small things on the floor
    local breakables, solid = {}, {}
    for _, room in map.rooms do
        breathe()
        local r, kind, id = room.rect, room.kind, room.id
        local c = Gen.center(r)
        local rug = th.rugs[kind == "chest" and map.boss_room >= 0 and "boss" or kind]
        if rug then put(ops, rug, vox(c.x) + 13, vox(c.y) + 13, 0, 0) end
        if kind == "rest" then put(ops, "spring", vox(c.x) + 13, vox(c.y) + 13, 0, 0) solid[key(c.x, c.y) + 1] = true end
        local function free(x, y, w, h)
            for yy = y, y + h - 1 do for xx = x, x + w - 1 do if taken[key(xx, yy)] or not Gen.has(r, xx, yy) then return false end end end
            return true
        end
        local function hold(x, y, w, h, soft) for yy = y, y + h - 1 do for xx = x, x + w - 1 do taken[key(xx, yy)] = "prop" if not soft then solid[key(xx, yy) + 1] = true end end end end
        -- corners: big things to the north, a fire in the others
        local corners = {{r.x, r.y, 1, 1, "n"}, {r.x + r.w - 1, r.y, -1, 1, "n"}, {r.x, r.y + r.h - 1, 1, -1, "s"}, {r.x + r.w - 1, r.y + r.h - 1, -1, -1, "s"}}
        for k, q in corners do
            local done = false
            local h = hash(seed, id, k, 5)
            if q[5] == "n" and kind ~= "start" then
                for _, b in th.big do
                    if (not b.rooms or b.rooms[kind]) and h < b.share then
                        local x0, y0 = q[3] > 0 and q[1] or q[1] - b.w + 1, q[2]
                        if free(x0, y0, b.w, b.h) then
                            hold(x0, y0, b.w, b.h)
                            put(ops, b[1], (vox(x0) + vox(x0 + b.w)) / 2, (vox(y0) + vox(y0 + b.h)) / 2, 0, 0)
                            done = true
                        end
                        break
                    end
                    h -= b.share
                end
            end
            if not done and free(q[1], q[2], 1, 1) and hash(seed, id, k, 6) < th.fires then
                hold(q[1], q[2], 1, 1)
                put(ops, P .. "brazier", vox(q[1]) + 13, vox(q[2]) + 13, 0, 0)
                burns(vox(q[1]) + 13, vox(q[2]) + 13, 1.8)
            end
        end
        -- along the walls; what looks somewhere looks into the room
        for y = r.y, r.y + r.h - 1 do for x = r.x, r.x + r.w - 1 do
            local side = y == r.y and "n" or y == r.y + r.h - 1 and "s" or x == r.x and "w" or x == r.x + r.w - 1 and "e" or nil
            if side and not taken[key(x, y)] and (side == "n" or side == "s" or y % 2 == 0) then
                local h = hash(seed, x, y, 7)
                for _, e in th.edge do
                    if (not e.rooms or e.rooms[kind]) and not (e.high and side == "s") then
                        if h < e.share then
                            local w = e.w or 1
                            local tw, td = side == "n" and w or side == "s" and w or 1, (side == "e" or side == "w") and w or 1
                            if free(x, y, tw, td) then
                                hold(x, y, tw, td, SOFT[e[1]])
                                local turn = side == "n" and 0 or side == "s" and 180 or side == "w" and 270 or 90
                                put(ops, e[1], (vox(x) + vox(x + tw)) / 2, (vox(y) + vox(y + td)) / 2, 0, turn)
                            end
                            break
                        end
                        h -= e.share
                    end
                end
                if not taken[key(x, y)] and kind ~= "chest" and hash(seed, x, y, 8) < 0.055 then
                    taken[key(x, y)] = "prop"
                    table.insert(breakables, {room = id, x = (vox(x) + 13) * V, z = (vox(y) + 13) * V, model = th.breakables[1 + floor(hash(seed, x, y, 9) * #th.breakables)]})
                end
            end
        end end
        -- on the floor
        for y = r.y + 1, r.y + r.h - 2 do for x = r.x + 1, r.x + r.w - 2 do
            local t = taken[key(x, y)]
            if (not t or t == "spawn") and not (rug and math.abs(x - c.x) <= 2 and math.abs(y - c.y) <= 1) then
                local h = hash(seed, x, y, 10)
                for _, d in th.decals do
                    if not d.rooms or d.rooms[kind] then
                        if h < d.share then put(ops, d[1], vox(x) + 13, vox(y) + 13, 0, floor(h * 7919) % 4 * 90) break end
                        h -= d.share
                    end
                end
            end
        end end
    end
    return {ops = ops, solid = solid, breakables = breakables, gate = gate, fires = fires}
end

-- Digs the place out for a floor (base = how deep its outside lies) or gives it back to the grass.
function Build.empty(corner, base, grass)
    local list = {}
    for i = 0, 3 do for k = 0, 2 do
        local x, z = corner.x - 17.5 + i * 44, corner.z - 20.25 + k * 44
        local d = k == 2 and 40 or 44
        local function b(y0, y1, m) table.insert(list, {min = {x = x, y = y0, z = z}, max = {x = x + 44, y = y1, z = z + d}, material = m}) end
        if grass then
            b(-8, -0.25, "dirt")
            b(-0.25, 0, "grass")
            b(0, 8)
        else b(base, 8) end
    end end
    game.edits(list)
end
-- Places up to `n` of the plan's things from number `i` on; returns where to go on, nil when it is done.
function Build.place(ops, i, n, corner)
    local last = min(i + n - 1, #ops)
    for k = i, last do
        local o = ops[k]
        if o.edits then
            local list = {}
            for _, e in o.edits do
                table.insert(list, {min = {x = e.min.x + corner.x, y = e.min.y, z = e.min.z + corner.z}, max = {x = e.max.x + corner.x, y = e.max.y, z = e.max.z + corner.z}, material = e.material})
            end
            game.edits(list)
        else game.stamp(o[1], {x = corner.x + o[2] * V, y = o[3] * V, z = corner.z + o[4] * V}, o[5]) end
    end
    return last < #ops and last + 1 or nil
end
return Build
