-- world: none
-- Saves whole tables in the player's saved values (300 letters each), and the Kingdom's in every member's.
local Store = {}
local PIECE, EVERY = 290, 3
local waiting, shared, due, packers = {}, {}, 0, {}

local function enc(v, out)
    local t = type(v)
    if t == "number" then table.insert(out, (v == math.floor(v) and math.abs(v) < 1e15) and string.format("%d;", v) or string.format("%.6g;", v))
    elseif t == "boolean" then table.insert(out, v and "T" or "F")
    elseif t == "string" then if string.find(v, "[\128-\255]") then v = string.gsub(v, ".", function(c) return string.format("%02x", string.byte(c)) end) table.insert(out, "x" .. #v .. ":" .. v) -- a piece may end inside a letter
        else table.insert(out, "s" .. #v .. ":" .. v) end
    elseif t == "table" then
        table.insert(out, "{")
        for k, x in v do
            if type(x) ~= "function" and x ~= nil then enc(k, out) enc(x, out) end
        end
        table.insert(out, "}")
    else table.insert(out, "F") end
end
local function dec(s, i)
    local c = string.sub(s, i, i)
    if c == "T" then return true, i + 1 elseif c == "F" then return false, i + 1 end
    if c == "s" or c == "x" then
        local colon = string.find(s, ":", i, true)
        local n = tonumber(string.sub(s, i + 1, colon - 1))
        local text = string.sub(s, colon + 1, colon + n)
        if c == "x" then text = string.gsub(text, "%x%x", function(h) return string.char(tonumber(h, 16)) end) end
        return text, colon + n + 1
    elseif c == "{" then
        local t = {}
        i += 1
        while string.sub(s, i, i) ~= "}" do
            if i > #s then error("saved table is cut short") end
            local k, v
            k, i = dec(s, i)
            v, i = dec(s, i)
            t[k] = v
        end
        return t, i + 1
    end
    local stop = string.find(s, ";", i, true)
    if not stop then error("saved table is cut short") end
    return tonumber(string.sub(s, i, stop - 1)), stop + 1
end
function Store.encode(t) local out = {} enc(t, out) return table.concat(out) end
function Store.decode(s) return (dec(s, 1)) end

-- Two copies in turn, so a save that is cut off never costs the last good one.
local function write(p, key, t, packed)
    local s = packed and packed[t] or Store.encode(t)
    if packed then packed[t] = s end    -- the Kingdom is the same text for every member
    local side = game.data(p, key .. ".side") == "a" and "b" or "a"
    local n = math.ceil(#s / PIECE)
    for i = 1, n do game.set_data(p, key .. "." .. side .. i, string.sub(s, (i - 1) * PIECE + 1, i * PIECE)) end
    local had = game.data(p, key .. "." .. side .. "n") or 0
    for i = n + 1, had do game.set_data(p, key .. "." .. side .. i, nil) end
    game.set_data(p, key .. "." .. side .. "n", n)
    game.set_data(p, key .. ".side", side)
end
local function read(p, key, side)
    local n = game.data(p, key .. "." .. side .. "n")
    if not n then return nil end
    local parts = {}
    for i = 1, n do
        local piece = game.data(p, key .. "." .. side .. i)
        if not piece then return nil end
        table.insert(parts, piece)
    end
    local ok, t = pcall(Store.decode, table.concat(parts))
    return ok and t or nil
end
function Store.load(p, key)
    local w = waiting[p] and waiting[p][key]
    if w then return w end
    local side = game.data(p, key .. ".side")
    if not side then return nil end
    return read(p, key, side) or read(p, key, side == "a" and "b" or "a")
end
function Store.save(p, key, t)
    waiting[p] = waiting[p] or {}
    waiting[p][key] = t
end
-- fn(p) hands over (Store.save) what a part has changed; asked right before everything is written, so that one moment is saved, not two:
-- a piece that went to the Bank is never in both places.
function Store.packer(fn) table.insert(packers, fn) end
function Store.flush(p, packed)
    for _, fn in packers do
        local ok, err = pcall(fn, p)
        if not ok then game.log("saving: " .. tostring(err)) end
    end
    for key, t in waiting[p] or {} do write(p, key, t, packed) end
    waiting[p] = nil
end

function Store.shared(key)
    local s = shared[key]
    if not s then s = {n = 0} shared[key] = s end
    return s.t
end
function Store.save_shared(key, t)
    local s = shared[key] or {n = 0}
    shared[key] = s
    s.t = t
    s.n += 1
    local both = {n = s.n, t = t}
    for _, p in game.players() do Store.save(p, "kingdom." .. key, both) end
end
-- A member who comes in may carry a newer Kingdom than the server remembers.
function Store.join(p, keys)
    local newer = false
    for _, key in keys do
        local had = Store.load(p, "kingdom." .. key)
        local s = shared[key]
        if had and (not s or had.n > s.n) then shared[key] = {n = had.n, t = had.t} newer = true end
    end
    return newer
end
function Store.tick(dt)
    due += dt
    if due < EVERY then return end
    due = 0
    local packed = {}
    for _, p in game.players() do Store.flush(p, packed) end
    for p in waiting do if not game.entity(p) then waiting[p] = nil end end
end
return Store
