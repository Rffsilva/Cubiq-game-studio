-- world: house
-- Housecat, chapter 1: the house. Days go by; you are a cat in them.
local P, U, H, Y, M, C, F = require("places"), require("util"), require("house"), require("prey"), require("him"), require("cat"), require("fight")

local DAY_MINUTES = 13
local day, started, sleeping, napping, clock = 1, false, false, false, 0

-- Three small things a day. None of them has to be done.
local THINGS = {
    ate = { "Eat from your bowl", 1 }, fly = { "Catch flies", 3 }, sun = { "Settle in a patch of sun", 1 }, mouse = { "Catch a mouse", 1 },
    gift = { "Bring your human a mouse", 1 }, lap = { "Sit on his lap in the evening", 1 }, broke = { "Push something off an edge", 1 },
    new = { "Find a new favourite spot", 1 }, scratch = { "Scratch the post", 1 }, rub = { "Rub against your human", 2 }, drank = { "Drink some water", 1 },
}
local ORDER = { "fly", "mouse", "lap", "broke", "new", "gift", "rub", "sun", "scratch", "drank" }
local FIRST = { { "ate", "sun", "fly" }, { "mouse", "rub", "broke" }, { "gift", "new", "lap" } }

local function note(p, text, seconds)
    game.ui_set(p, "note", text)
    local c = C.cats[p]
    c.note = (c.note or 0) + 1
    local n = c.note
    game.after(seconds or 5, function() if C.cats[p] and c.note == n then game.ui_set(p, "note", nil) end end)
end

local function keep(p, key, v) game.set_data(p, key, v) end
local function count(p, key, n) local v = (game.data(p, key) or 0) + (n or 1) keep(p, key, v) return v end

-- The hour goes by faster in a nap and slower while a cat focuses
local function set_clock(hour) game.set_time_of_day(hour, DAY_MINUTES / (napping and 3 or 1) / U.rate) end

local function spots(p)
    local n = 0
    for _, s in P.spots do if game.data(p, "spot_" .. s[1]) then n = n + 1 end end
    for _, s in { "lap", "sun" } do if game.data(p, "spot_" .. s) then n = n + 1 end end
    return n
end

local function show_list(p)
    local c = C.cats[p]
    for i = 1, 3 do
        local t = c.list[i]
        local q = THINGS[t.key]
        game.ui_set(p, "t" .. i, q[1] .. (q[2] > 1 and ("  " .. math.min(t.n, q[2]) .. "/" .. q[2]) or ""))
        game.ui_set(p, "t" .. i .. "c", t.n >= q[2] and "#A9D18E" or "#F4E9D0")
        game.ui_set(p, "d" .. i, t.n >= q[2] and "*" or "")
    end
end

local function save_list(p)
    local s = {}
    for i, t in C.cats[p].list do s[i] = t.key .. "=" .. t.n end
    keep(p, "list", table.concat(s, ","))
    keep(p, "list_day", day)
end

local function new_list(p)
    local c, keys = C.cats[p], FIRST[day]
    if not keys then
        local k, from = {}, (day * 7) % #ORDER
        for i = 0, #ORDER - 1 do
            local key = ORDER[(from + i * 3) % #ORDER + 1]
            if #k < 3 and not (key == "new" and spots(p) >= #P.spots + 2) then k[#k + 1] = key end
        end
        keys = k
    end
    c.list = {}
    for i, k in keys do c.list[i] = { key = k, n = 0 } end
    save_list(p)
    show_list(p)
end

local function did(p, key)
    local c = C.cats[p]
    for _, t in c.list do
        if t.key == key and t.n < THINGS[key][2] then
            t.n = t.n + 1
            save_list(p)
            show_list(p)
            if t.n == THINGS[key][2] then
                game.sound_to(p, "done_chime", 0.8)
                c.health = math.min(100, c.health + 10)
                local all = true
                for _, o in c.list do if o.n < THINGS[o.key][2] then all = false end end
                if all then count(p, "good_days") game.after(3, function() if C.cats[p] then note(p, "All three. A good day to be a cat.", 6) end end) end
            end
        end
    end
end

local function flash(p)
    game.ui_set(p, "dark", "#C0281E66")
    game.after(0.18, function() if not sleeping then game.ui_set(p, "dark", nil) end end)
end

-- No health left: nobody dies here. You crawl off to your bed and wake up there a little later, half well
function C.knocked_out(p, c)
    c.out = true
    C.focus(c, false)
    if c.mouse then C.drop(c) end
    game.after(0.4, function() if C.cats[p] then game.ui_set(p, "dark", "#05060CFF") game.ui_set(p, "asleep", "You crawl off to your bed") end end)
    game.after(3.2, function()
        if not C.cats[p] or sleeping then c.out = nil return end
        game.move(p, P.start, 0)
        c.health, c.out = 50, nil
        game.ui_set(p, "dark", nil)
        game.ui_set(p, "asleep", nil)
        note(p, "Better. Resting heals, and it heals faster in a good spot.", 5)
    end)
end
Y.on_wasp = function(p, id) if C.cats[p] and not sleeping then C.duel(C.cats[p], id) end end

-- What a fight has to say
local CUES = { cue_dodge = "SPACE", cue_strike = "CLICK" }
F.on = function(p, what)
    local c = C.cats[p]
    if not c then return end
    if CUES[what] then return game.ui_set(p, "cue", CUES[what]) end
    if what == "too_hungry" then c.empty_till = game.time() + 1.6 return end
    game.ui_set(p, "cue", nil)
    if what ~= "won" and what ~= "lost" then return end
    game.ui_set(p, "list_on", true)
    C.home(c, what == "won")
    if what == "lost" then return C.on(p, "out") end
    game.after(0.12, function() if not sleeping then game.ui_set(p, "dark", nil) end end)
    count(p, "wasps")
    c.food = math.min(100, c.food + 12)
    H.dead_wasp(U.ahead(c.pos, c.yaw, 1.9))
    if not game.data(p, "met_wasp") then keep(p, "met_wasp", true) game.after(2.4, function() if C.cats[p] then note(p, "A wasp? What wasp.", 4) end end) end
end

C.on = function(p, what, x)
    local c = C.cats[p]
    local hour = game.time_of_day() or 8
    if what == "fly" then
        count(p, "flies") did(p, "fly")
        game.float_text(p, "+ crunchy", { color = "#CFE8A0", size = 28, player = p })
    elseif what == "duel" then
        game.ui_set(p, "list_on", nil)
        game.ui_set(p, "note", nil)
        game.ui_set(p, "prompt", nil)
    elseif what == "focus" then
        if x and not game.data(p, "focused") then keep(p, "focused", true) note(p, "Everything slows down but you. It uses up food. F again ends it.", 6) end
    elseif what == "too_hungry" then
        c.empty_till = game.time() + 1.6
        note(p, "Too hungry for that. Find something to eat.", 4)
    elseif what == "treat" then
        game.float_text(p, "+ sausage", { color = "#F2A93B", size = 28, player = p })
    elseif what == "hurt" then
        flash(p)
        if not game.data(p, "stung") then keep(p, "stung", true) note(p, "A wasp. F slows it down: step aside, or strike. Rest anywhere to heal.", 7) end
    elseif what == "out" then
        flash(p)
        C.knocked_out(p, c)
    elseif what == "mouse" then
        count(p, "mice") did(p, "mouse")
        note(p, "Got it. E eats it. Or carry it to him: he should have it.", 6)
    elseif what == "gift" then count(p, "gifts") did(p, "gift") c.health = math.min(100, c.health + 20)
    elseif what == "ate" or what == "drank" or what == "rub" then did(p, what)
    elseif what == "settle" then
        if c.sun then did(p, "sun") end
        if x.key == "lap" then did(p, "lap") end
        if c.sun and not game.data(p, "spot_sun") then keep(p, "spot_sun", true) if not x.key then x.key = "sun" x.name = "a patch of sun" x.new = true end end
        if x.key and (x.new or not game.data(p, "spot_" .. x.key)) then
            keep(p, "spot_" .. x.key, true)
            did(p, "new")
            game.sound_to(p, "done_chime", 0.6)
            note(p, "New favourite spot: " .. x.name .. ".  " .. spots(p) .. " of " .. (#P.spots + 2), 5)
        end
        if x.key == "desk" and M.doing == "work" then M.say({ "mrm! NOT ON THE PAPERS mrm." }) end
    elseif what == "meow" then
        local r = M.called(c.pos, hour)
        if r == "wake" then note(p, "He is awake now. Well done.", 4) game.set_time_of_day(6.9, DAY_MINUTES) end
    elseif what == "badge" then note(p, "His badge. \"BUREAU OF QUIET SKIES\". It smells of rain and of metal.", 6) keep(p, "saw_badge", true)
    elseif what == "crate" then
        note(p, (hour >= 22.8 or hour < 5) and "It hums. Your whiskers stand straight up. Something in there hums back." or "He brought this home from work. It is a little warm, and it is not a good box.", 6)
        keep(p, "saw_crate", true)
    elseif what == "sleep" then C.sleep() end
end

H.on_broken = function(b)
    game.sound("smash", b.pos, 1)
    if sleeping then return end
    M.crash(b.pos)
    for p, c in C.cats do if U.flat(c.pos, b.pos) < 14 then count(p, "broken") did(p, "broke") end end
end
M.on_say = function(text) end

local function morning(hour)
    H.set_table()
    H.new_treats()
    Y.clear()
    H.food = 0
    H.food = 0 H.show_food()
    game.set_time_of_day(hour, DAY_MINUTES)
    clock = hour
    M.day = day
    M.skip(hour)
end

function C.sleep()
    if sleeping then return end
    sleeping = true
    for _, c in C.cats do C.focus(c, false) end
    game.ui_set(nil, "dark", "#05060CFF")
    game.ui_set(nil, "asleep", "Day " .. day + 1)
    game.sound("purr", nil, 0.5)
    game.after(3, function()
        day = day + 1
        for p, c in C.cats do
            keep(p, "day", day)
            c.food, c.health = math.max(15, c.food - 25), 100
            new_list(p)
        end
        morning(6.6)
    end)
    game.after(4.2, function()
        sleeping = false
        game.ui_set(nil, "asleep", nil)
        game.ui_set(nil, "dark", nil)
        for p, c in C.cats do
            C.rise(c)
            note(p, "Morning. The bowl is empty, and he is still asleep. A meow might help.", 6)
        end
    end)
end

local HELP = {
    { 1.5, "You are a cat. This is your house. The mouse looks around, W A S D walks.", 7 },
    { 9.5, "He is up, and there is the sound of a bowl in the kitchen, past the hall.", 7 },
    { 18, "Hold the right mouse button to creep, and click to pounce.", 7 },
    { 27, "F: focus, and the world slows down. C: zoomies. Both use up food.", 7 },
}

game.on("join", function(p, name)
    if not started then
        started = true
        day = game.data(p, "day") or 1
        game.set_digging(false)
        game.set_fall_limit(0)
        H.furnish()
        M.start(6.5)
        morning(day == 1 and 6.8 or 6.6)
    end
    local c = C.join(p)
    game.move(p, P.start, 0)
    c.food, c.health = game.data(p, "food") or 35, game.data(p, "health") or 100
    game.ui(p, "hud")
    game.ui_set(p, "hud_on", true)
    game.ui_set(p, "list_on", true)
    local saved = game.data(p, "list_day") == day and game.data(p, "list")
    if saved then
        c.list = {}
        for k, n in string.gmatch(saved, "([%w_]+)=(%d+)") do c.list[#c.list + 1] = { key = k, n = tonumber(n) } end
        show_list(p)
    else new_list(p) end
    keep(p, "list_day", day)
    if day == 1 and not game.data(p, "helped") then
        for _, h in HELP do game.after(h[1], function() if C.cats[p] then note(p, h[2], h[3]) end end) end
        game.after(29, function() if C.cats[p] then keep(p, "helped", true) end end)
    end
    game.loop_to(p, "music", "music_day", { volume = 0.32, fade = 4 })
end)
game.on("leave", C.leave)

-- Menu ------------------------------------------------------------------------
local function menu(p, open)
    local c = C.cats[p]
    c.menu = open
    if open then
        local g = function(k) return game.data(p, k) or 0 end
        game.ui_set(p, "m_days", "Day " .. day .. "   Good days: " .. g("good_days"))
        game.ui_set(p, "m_hunt", "Flies: " .. g("flies") .. "   Mice: " .. g("mice") .. "   Wasps: " .. g("wasps"))
        game.ui_set(p, "m_gift", "Presents for him: " .. g("gifts"))
        game.ui_set(p, "m_broke", "Fell all by itself: " .. g("broken"))
        game.ui_set(p, "m_spots", "Favourite spots: " .. spots(p) .. " of " .. (#P.spots + 2))
        game.ui_set(p, "m_music", c.quiet_music and "Music: off" or "Music: on")
        game.ui(p, "menu")
        -- A moment later: the screen has to reach the player before the world stands still.
        game.after(0.2, function() if c.menu then game.pause(true) end end)
    else
        game.pause(false)
        game.ui(p, "hud")
    end
end

local music
game.on("ui_click", function(p, id)
    local c = C.cats[p]
    if not c then return end
    if id == "close" then menu(p, false)
    elseif id == "music" then
        c.quiet_music = not c.quiet_music
        game.ui_set(p, "m_music", c.quiet_music and "Music: off" or "Music: on")
        music = nil
    elseif id == "quit" then
        keep(p, "food", c.food) keep(p, "health", c.health)
        game.pause(false)
        game.quit(p)
    end
end)

game.on("action", function(p, which)
    local c = C.cats[p]
    if not c or sleeping then return end
    if which == "menu" then return menu(p, not c.menu) end
    if c.menu or c.out then return end
    if c.duel then return F.press(c.duel, which) end
    if which == "primary" then if c.rest then C.rise(c) else C.strike(c) end
    elseif which == "interact" then C.act(c, game.time_of_day() or 8) end
end)
game.on("control", function(p, name, down)
    local c = C.cats[p]
    if not c or not down or sleeping or c.menu or c.out then return end
    if c.duel then return F.press(c.duel, name) end
    if name == "meow" then C.meow(c)
    elseif name == "focus" then C.focus(c, not c.focus)
    elseif name == "zoomies" then C.zoomies(c)
    elseif name == "settle" then if c.rest then C.rise(c) elseif not c.doing then C.settle(c) end end
end)

local function clock_text(h) return string.format("%02d:%02d", math.floor(h), math.floor((h % 1) * 6) * 10) end

local slow = 0
game.on("tick", function(dt)
    if not started then return end
    local hour = game.time_of_day() or 8
    if hour < clock - 12 then                                               -- midnight went by with nobody asleep
        day = day + 1
        for p in C.cats do keep(p, "day", day) keep(p, "list_day", day) new_list(p) end
        game.after(0.1, H.set_table)
    end
    clock = hour
    local rate = 1
    for p, c in C.cats do C.tick(p, c, dt, hour) if c.focus then rate = C.SLOW end end
    if rate ~= U.rate then U.rate = rate Y.pace() if not sleeping then set_clock(hour) end end
    F.tick(dt)
    U.clock = U.clock + dt * rate
    H.pace(dt)
    Y.tick(dt * rate, hour)
    M.tick(dt * rate, hour, day)
    slow = slow + dt
    if slow < 0.25 then return end
    -- While every cat naps by day the hours go faster
    local all, any = true, false
    for _, c in C.cats do any = true if not (c.rest and c.rest.curled) then all = false end end
    local fast = any and all and not C.may_sleep(hour) and hour > 6.9
    if fast ~= napping and not sleeping then napping = fast set_clock(hour) end
    for p, c in C.cats do
        C.slow(p, c, slow, hour, napping)
        game.ui_set(p, "food", math.floor(c.food))
        game.ui_set(p, "health", math.floor(c.health))
        game.ui_set(p, "clock", clock_text(hour))
        game.ui_set(p, "day", "Day " .. day)
        local text = C.option(c, hour)
        game.ui_set(p, "prompt", text and not sleeping and not c.duel and text or nil)
        game.ui_set(p, "state", c.rest and (c.rest.lap and "On his lap" or c.sun and "Warm in the sun" or napping and "Dozing" or "Resting") or c.focus and "Focus" or c.health < 35 and "Hurt: rest somewhere" or c.food < 15 and "Hungry" or nil)
        game.ui_set(p, "health_c", c.health < 35 and "#FF4038" or "#E0574F")
        game.ui_set(p, "food_c", (game.time() < (c.empty_till or 0) or c.food < 15) and "#FF7A3C" or c.focus and "#7FD6E8" or "#F2A93B")
        c.saved = (c.saved or 0) + slow
        if c.saved > 8 then c.saved = 0 keep(p, "food", c.food) keep(p, "health", c.health) end
        local track = (hour > 20 or hour < 6) and "music_night" or "music_day"
        game.loop_to(p, "music", not c.quiet_music and not c.duel and track or nil, { volume = c.focus and 0.08 or c.rest and 0.42 or 0.3, fade = c.focus and 0.4 or 2 })
    end
    slow = 0
    H.evening(hour, M.doing)
    H.odd(hour, day)
    game.loop("outside", (hour > 6 and hour < 19) and "birds" or "crickets", { volume = 0.22, fade = 6, at = { x = 18, y = 4, z = 46 } })
    -- Dusk is lifted a little, night stays blue but readable: a cat sees well in the dark
    local dark = U.clamp(math.max(hour - 16.6, 6.9 - hour) / 1.6, 0, 1)
    game.set_lighting({ exposure = 1.55 + 0.25 * dark, ambient = 2.2 + 0.5 * dark, warmth = 0.12 + 0.2 * dark })
    for p, c in C.cats do if c.focus then game.set_lighting({ saturation = 0.45, vignette = 0.5, warmth = -0.25, exposure = 1.3 + 0.1 * dark, ambient = 1.8 + 0.4 * dark }, p) end end
end)
