-- Reads the saves of version 0.2 and older (smooth world, counts instead of slots).
-- world: none
local M = {}
---------------------------------------------------------------- saving edits as text

-- One edit is 13 characters: what (1), low corner (3 x 3), size (3), all in 1/16 m.
local ALPHA = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz-_"
local BACK = {}
for i = 1, 64 do
    BACK[string.byte(ALPHA, i)] = i - 1
end
local CODE = {
    dig = "x", blast = "!", dirt = "a", sod = "b", stone = "c", sand = "d", log = "e", leaves = "f", planks = "g", glass = "h", brick = "i",
    workbench = "j", kiln = "k", chest = "l", door = "m", bed = "n", lantern = "o", slab = "p", keg = "q", heartstone = "r",
    tilled = "s", crop = "t", coal = "u", iron = "v", glowshard = "w", starstone = "y",
}
local KIND = {}
for k, c in CODE do
    KIND[c] = k
end
M.EACH = 13
M.PER_KEY = 22

local function num(n, len)
    local out = ""
    for _ = 1, len do
        out = string.sub(ALPHA, n % 64 + 1, n % 64 + 1) .. out
        n = n // 64
    end
    return out
end

function M.pack(kind, lo, hi)
    local s = CODE[kind]
    for _, a in { "x", "y", "z" } do
        s ..= num(math.clamp(math.round(lo[a] * 16) + 131072, 0, 262143), 3)
    end
    for _, a in { "x", "y", "z" } do
        s ..= num(math.clamp(math.round((hi[a] - lo[a]) * 16), 1, 63), 1)
    end
    return s
end

function M.unpack(text)
    local kind = KIND[string.sub(text, 1, 1)]
    if not kind or #text ~= M.EACH then
        return nil
    end
    local function read(at, len)
        local n = 0
        for i = at, at + len - 1 do
            n = n * 64 + (BACK[string.byte(text, i)] or 0)
        end
        return n
    end
    local lo, hi = {}, {}
    for i, a in { "x", "y", "z" } do
        lo[a] = (read(2 + (i - 1) * 3, 3) - 131072) / 16
        hi[a] = lo[a] + read(10 + i, 1) / 16
    end
    return kind, lo, hi
end

return M
