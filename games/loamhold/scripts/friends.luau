-- Playing together: opening the game to others, with a password of one's own
-- or none, and joining by a short game number in place of an address and a key.
-- world: none
local on_server = require("on_server")
local M = {}

local PORT = 7800
local OPEN = "loamhold" -- the key when there is no password: every Loamhold knows it
local ONLINE = "play.cubiqengine.com:7800" -- the server that is always on (server/README.md)

-- Whoever's computer runs the game: the first one in it. On the server: nobody.
function M.is_host(p)
    if on_server then
        return false
    end
    for _, q in game.players() do
        if q < p then
            return false
        end
    end
    return true
end

-- An address as a number people can say aloud. 192.168.a.b (nearly every home):
-- a * 256 + b, at most five digits. 10.a.b.c: eight digits. Any other: ten.
function M.number(address)
    local a, b, c, d, port = string.match(address, "^(%d+)%.(%d+)%.(%d+)%.(%d+):(%d+)$")
    if not a then
        return address
    end
    a, b, c, d, port = tonumber(a), tonumber(b), tonumber(c), tonumber(d), tonumber(port)
    local n
    if a == 192 and b == 168 then
        n = string.format("%d", c * 256 + d)
    elseif a == 10 then
        n = string.format("%08d", (b * 256 + c) * 256 + d)
    else
        n = string.format("%010.0f", ((a * 256 + b) * 256 + c) * 256 + d)
    end
    return if port == PORT then n else n .. "-" .. string.format("%d", port)
end

-- What was typed as an address the engine takes, or nil. A whole address is fine too.
function M.address(text)
    text = string.gsub(text or "", "%s", "")
    local digits, port = string.match(text, "^(%d+)%-?(%d*)$")
    if not digits then
        return if string.find(text, "[%.:]") then text else nil
    end
    local n = tonumber(digits)
    local host
    if #digits <= 5 then
        if n > 65535 then
            return nil
        end
        host = string.format("192.168.%d.%d", n // 256, n % 256)
    elseif #digits == 8 then
        if n >= 2 ^ 24 then
            return nil
        end
        host = string.format("10.%d.%d.%d", n // 65536, n // 256 % 256, n % 256)
    elseif #digits == 10 then
        if n >= 2 ^ 32 then
            return nil
        end
        host = string.format("%d.%d.%d.%d", n // 2 ^ 24, n // 65536 % 256, n // 256 % 256, n % 256)
    else
        return nil
    end
    return host .. ":" .. (if port ~= "" then port else tostring(PORT))
end

local function clean(text)
    return string.lower(string.match(text or "", "^%s*(.-)%s*$"))
end

---------------------------------------------------------------- the games joined before

-- "me_joined1" is the last one: "address|name|key". The name is the player's own word for it.
local KEEP = 4

local function joined(p)
    local out = {}
    for i = 1, KEEP do
        local to, name, k = string.match(game.data(p, "me_joined" .. i) or "", "^([^|]*)|([^|]*)|(.*)$")
        if to then
            table.insert(out, { to = to, name = name, key = k })
        end
    end
    return out
end

local function write_joined(p, list)
    for i = 1, KEEP do
        local g = list[i]
        game.set_data(p, "me_joined" .. i, if g then g.to .. "|" .. g.name .. "|" .. g.key else nil)
    end
end

-- This game closes the moment another one has let the player in, and nothing here hears of it.
-- So the way there is noted, struck out by whatever they click next (they are still here: it
-- did not work), and counts as joined when their own game opens again.
local function go(p, to, key)
    game.set_data(p, "me_join_try", to .. "||" .. key)
    game.join(p, to, key)
end

function M.stayed(p)
    if game.data(p, "me_join_try") then
        game.set_data(p, "me_join_try", nil)
    end
end

game.on("join", function(p)
    local to, key = string.match(game.data(p, "me_join_try") or "", "^([^|]*)||(.*)$")
    M.stayed(p)
    if not to or on_server then
        return
    end
    local list = joined(p)
    local name = if to == ONLINE then "Our server" else ""
    for i, g in list do
        if g.to == to then
            name = g.name
            table.remove(list, i)
            break
        end
    end
    table.insert(list, 1, { to = to, name = name, key = key })
    write_joined(p, list)
end)

local function show_joined(p)
    local list = joined(p)
    game.ui_set(p, "j_any", #list > 0)
    for i = 1, KEEP do
        local g = list[i]
        game.ui_set(p, "j_to_" .. i, g and (if g.to == ONLINE then "Always open" else "Game " .. M.number(g.to)))
        game.ui_set(p, "j_name_" .. i, if g then g.name else "")
    end
end

---------------------------------------------------------------- what the page shows

function M.show(p, note)
    local mine = M.is_host(p)
    local open = game.hosting()
    local pw = game.data(p, "me_host_pw") or ""
    game.ui_set(p, "f_mine", mine)
    game.ui_set(p, "f_open", open ~= nil)
    game.ui_set(p, "f_number", open and M.number(open.address))
    game.ui_set(p, "f_pw", pw)
    game.ui_set(p, "f_locked", pw ~= "")
    game.ui_set(p, "f_auto", game.data(p, "me_host_auto") == true)
    game.ui_set(p, "f_to", game.data(p, "me_join_to") or "")
    game.ui_set(p, "f_to_pw", game.data(p, "me_join_pw") or "")
    game.ui_set(p, "f_note", note or "")
    show_joined(p)
end

---------------------------------------------------------------- hosting

function M.open(p)
    if not M.is_host(p) then
        return
    end
    local pw = game.data(p, "me_host_pw") or ""
    local _, why = game.host({ key = if pw == "" then OPEN else pw })
    return why
end

-- Into a world: open at once, for those who want that every time.
function M.entered(p)
    if game.data(p, "me_host_auto") == true and not game.hosting() then
        M.open(p)
    end
end

local press = {}
M.press = press

function press.f_host(p)
    local why = M.open(p)
    M.show(p, why)
end

function press.f_stop(p)
    if M.is_host(p) then
        game.stop_hosting()
    end
    M.show(p)
end

function press.f_leave(p)
    game.leave(p)
end

-- A click on a button reaches the game before the text that was just typed
-- into a field (the field lets go of it a moment later): wait for it.
local function when_typed(p, fn)
    game.after(0.3, function()
        if game.entity(p) then
            fn(p)
        end
    end)
end

local function join_friend(p)
    local to = M.address(game.data(p, "me_join_to"))
    if not M.is_host(p) then
        return
    elseif not to then
        M.show(p, "Type the game number your friend sees on this page.")
        return
    end
    M.show(p, "Looking for your friend's game. This can take a few seconds.")
    local pw = game.data(p, "me_join_pw") or ""
    go(p, to, if pw == "" then OPEN else pw)
end

function M.show_online(p, note)
    game.ui_set(p, "o_pw", game.data(p, "me_online_pw") or "")
    game.ui_set(p, "f_note", note or "")
end

local function join_online(p)
    if not M.is_host(p) then
        return
    end
    M.show_online(p, "Looking for the server. This can take a few seconds.")
    local pw = game.data(p, "me_online_pw") or ""
    go(p, ONLINE, if pw == "" then OPEN else pw)
end

function press.o_join(p)
    when_typed(p, join_online)
end

function M.input_online(p, id, text)
    if id == "o_pw" then
        game.set_data(p, "me_online_pw", clean(text))
        M.show_online(p)
    end
end

function press.f_join(p)
    when_typed(p, join_friend)
end

function press.j_go(p, _t, n)
    local g = joined(p)[n]
    if g and M.is_host(p) then
        M.show(p, "Looking for " .. (if g.name ~= "" then g.name else "the game") .. ". This can take a few seconds.")
        go(p, g.to, g.key)
    end
end

function press.j_forget(p, _t, n)
    local list = joined(p)
    if list[n] then
        table.remove(list, n)
        write_joined(p, list)
    end
    M.show(p)
end

-- Something was typed or switched on the page. True when it was ours.
function M.input(p, id, text)
    if id == "f_pw" then
        game.set_data(p, "me_host_pw", clean(text))
        -- an open game takes the new password at once, if nobody would be sent away
        if M.is_host(p) and game.hosting() and #game.players() == 1 then
            game.stop_hosting()
            M.open(p)
        end
    elseif id == "f_to" then
        game.set_data(p, "me_join_to", clean(text))
    elseif id == "f_to_pw" then
        game.set_data(p, "me_join_pw", clean(text))
    elseif id == "f_auto" then
        game.set_data(p, "me_host_auto", text == true or text == "true")
    elseif string.match(id, "^j_name_%d$") then
        local list = joined(p)
        local g = list[tonumber(string.sub(id, 8))]
        if g then
            g.name = string.gsub(string.match(text or "", "^%s*(.-)%s*$"), "|", "")
            write_joined(p, list)
        end
    else
        return false
    end
    M.show(p)
    return true
end

return M
