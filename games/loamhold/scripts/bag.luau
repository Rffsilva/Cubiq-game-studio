-- Stacks of items in slots: an inventory, a chest, a grid. Plain data, no game calls.
-- world: none
--
-- A stack is { id, n, left } (left: uses left, for tools and armour); an
-- inventory is a table of them by slot number, with gaps for empty slots.
local items = require("items")
local I = items.I
local M = {}

function M.new(id, n, left)
    return { id = id, n = n or 1, left = left or I[id].uses }
end

function M.max(id)
    return I[id].max
end

-- Put a stack into slots first..last: onto its like first, then the first
-- empty one. Returns what did not fit (or nil).
function M.put(slots, first, last, stack)
    local n, max = stack.n, I[stack.id].max
    if max > 1 then
        for i = first, last do
            local s = slots[i]
            if s and s.id == stack.id and s.n < max and n > 0 then
                local k = math.min(n, max - s.n)
                s.n += k
                n -= k
            end
        end
    end
    for i = first, last do
        if n > 0 and not slots[i] then
            local k = math.min(n, max)
            slots[i] = { id = stack.id, n = k, left = stack.left }
            n -= k
        end
    end
    return if n > 0 then { id = stack.id, n = n, left = stack.left } else nil
end

function M.count(slots, first, last, id)
    local n = 0
    for i = first, last do
        local s = slots[i]
        if s and s.id == id then
            n += s.n
        end
    end
    return n
end

function M.take(slots, first, last, id, n)
    if M.count(slots, first, last, id) < n then
        return false
    end
    for i = last, first, -1 do
        local s = slots[i]
        if s and s.id == id and n > 0 then
            local k = math.min(n, s.n)
            s.n -= k
            n -= k
            if s.n == 0 then
                slots[i] = nil
            end
        end
    end
    return true
end

-- One click on slot i with the stack `cur` on the mouse; returns the new one.
function M.click(slots, i, cur, right, accepts)
    local s = slots[i]
    if cur and accepts and not accepts(cur.id) then
        return cur
    end
    if not cur then
        if not s then
            return nil
        end
        local k = if right then math.ceil(s.n / 2) else s.n
        local out = { id = s.id, n = k, left = s.left }
        s.n -= k
        if s.n == 0 then
            slots[i] = nil
        end
        return out
    end
    if not s or (s.id == cur.id and I[s.id].max > 1) then
        local room = I[cur.id].max - (if s then s.n else 0)
        local k = math.min(room, if right then 1 else cur.n)
        if k > 0 then
            if s then
                s.n += k
            else
                slots[i] = { id = cur.id, n = k, left = cur.left }
            end
            cur.n -= k
        end
        return if cur.n > 0 then cur else nil
    end
    slots[i] = cur
    return s
end

-- What a slot on the screen shows.
function M.view(s, on)
    if not s then
        return if on then { on = true } else nil
    end
    local d = I[s.id]
    local tip = d.label
    if d.tip then
        tip ..= "\n" .. d.tip
    end
    if d.uses then
        tip ..= "\n" .. s.left .. " of " .. d.uses .. " uses left"
    end
    return { icon = "i_" .. s.id, count = s.n, left = d.uses and s.left / d.uses, tip = tip, on = on or nil }
end

---------------------------------------------------------------- as text, for saves

local A = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz-_"
local BACK = {}
for i = 1, 64 do
    BACK[string.byte(A, i)] = i - 1
end

function M.num(n, len)
    local out = ""
    for _ = 1, len do
        out = string.sub(A, n % 64 + 1, n % 64 + 1) .. out
        n = n // 64
    end
    return out
end

function M.read(text, at, len)
    local n = 0
    for i = at, at + len - 1 do
        n = n * 64 + (BACK[string.byte(text, i)] or 0)
    end
    return n
end

-- Five characters a slot: item, count, uses left. At most 60 slots.
function M.encode(slots, count)
    local out, any = {}, false
    for i = 1, count do
        local s = slots[i]
        if s then
            any = true
            out[i] = M.num(items.NUMBER[s.id], 2) .. M.num(s.n - 1, 1) .. M.num(s.left or 0, 2)
        else
            out[i] = "00000"
        end
    end
    return if any then table.concat(out) else nil
end

function M.decode(text)
    local slots = {}
    for i = 1, #(text or "") // 5 do
        local at = (i - 1) * 5 + 1
        local id = items.ORDER[M.read(text, at, 2)]
        if id then
            local uses = I[id].uses
            slots[i] = { id = id, n = M.read(text, at + 2, 1) + 1, left = uses and math.max(1, M.read(text, at + 3, 2)) }
        end
    end
    return slots
end

return M
