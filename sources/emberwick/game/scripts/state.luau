-- What the whole game remembers: the flames won, lamps lit, chests opened.
-- Shared by everyone playing and written into every player's saved data.
-- world: none
local S = {flames = {ember = true}, lamps = {}, done = {}, glimmers = 0, hearts = 0, pole = 0, oil = 0, pages = 0, buns = 0, bun_max = 0}
S.busy = false     -- a story scene is running: nobody fights
S.started = false
S.paused = false   -- everybody has the menu or the journal open: nothing attacks
S.dirty = false
S.FLAMES = {"ember", "tide", "blast", "gale"}
local NUMBERS = {"glimmers", "hearts", "pole", "oil", "pages", "buns", "bun_max"}

local function names(t)
    local out = {}
    for k, v in t do if v then table.insert(out, k) end end
    table.sort(out)
    return out
end
-- lists are cut into pieces: one saved text holds 300 characters
local function put_list(p, key, t)
    local text, n = "", 1
    for _, k in names(t) do
        if #text + #k > 280 then game.set_data(p, key .. n, text) text, n = "", n + 1 end
        text ..= k .. " "
    end
    game.set_data(p, key .. n, text)
    game.set_data(p, key .. (n + 1), nil)
end
local function get_list(p, key, into)
    local n = 1
    while true do
        local text = game.data(p, key .. n)
        if not text then return end
        for k in string.gmatch(text, "%S+") do into[k] = true end
        n += 1
    end
end
local function write()
    S.dirty = false
    for _, p in game.players() do
        put_list(p, "flames", S.flames) put_list(p, "lamps", S.lamps) put_list(p, "done", S.done)
        for _, k in NUMBERS do game.set_data(p, "s_" .. k, S[k]) end
        for k in S.done do if string.sub(k, 1, 2) == "q_" and not game.data(p, k) then game.set_data(p, k, true) end end
    end
end
function S.save() S.dirty = true end
S.flush = write
game.every(1.5, function() if S.dirty then write() end end)
function S.load(p)
    get_list(p, "flames", S.flames) get_list(p, "lamps", S.lamps) get_list(p, "done", S.done)
    for _, k in NUMBERS do S[k] = math.max(S[k], game.data(p, "s_" .. k) or 0) end
end
function S.set(name) if not S.done[name] then S.done[name] = true S.save() end end
function S.is(name) return S.done[name] == true end
-- a step of the story: the quest files wait for these names in each player's saved data
function S.flag(name)
    if S.done["q_" .. name] then return end
    S.done["q_" .. name] = true
    write()
    game.track(name, game.players()[1])
end
function S.count_flames()
    local n = 0
    for _, f in S.FLAMES do if f ~= "ember" and S.flames[f] then n += 1 end end
    return n
end
return S
