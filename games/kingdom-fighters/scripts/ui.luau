-- world: none
-- Screens. A menu says in plain words what it shows (a table, see "What a menu's view answers"); a painter per layout
-- (assets/ui, made by sources/kingdom-fighters/ui/screens.py) turns that into the values of the screen and remembers what each click does.
--
-- UI.menu(name, {screen = "grid", title = "Armory", live = seconds, view = function(p, s, args) return {...} end, open = , close = })
--   s: the menu's own state for this player while it is open (s.tab, s.page, s.say are the kit's); after every click the view is asked again.
-- What a menu's view answers (everything optional):
--   title, crumb, hint, tabs = {"A", "B"} (s.tab = 1..), info, empty, heading
--   tiles = {{icon, count, label, rim, bg, tip, on, dim, mark = "up"|"down"|"lock"|"on"|text, word, fn}}   (screens grid, worn, tree, great, realm, person)
--   side = {tiles with .name}, card = {icon, name, color, sub, text | long, rows = {{k, old, new, mood}}, chips = {{text, ok}}, state, bad, buttons = {{text, fn, main, off = "why not"}}}
--   rows = {{icon, title, sub, bar = {v, max, color}, note, on, buttons = {{text, fn}}, fn}}, cards = {{icon, title, sub, text, minis = {{icon, tip, lit}}, on, off, fn}}
local Go = require("go")
local Party = require("party")
local UI = {C = {pale = "#F6E3A8", gold = "#E8B84A", dark = "#8C6A2C", bone = "#ECDFC4", muted = "#B3A894", stone = "#29232E", deep = "#221D27", light = "#38303F", up = "#6FBF5A", down = "#E0605C", main = "#7A5A22",
    common = "#9A9298", uncommon = "#6FBF5A", rare = "#4A7FD0", epic = "#A66CFF", legendary = "#E8B84A", unique = "#FF8A3D"}}
local C = UI.C
UI.RARITY = {[0] = C.common, C.uncommon, C.rare, C.unique}
UI.RARITY_NAME = {[0] = "Normal", "Uncommon", "Rare", "Unique"}
local mods, stacks, shown, clicks, said, toasts, marks, closed = {}, {}, {}, {}, {}, {}, {}, {}
local I
do local ok, m = pcall(require, "menu_icons") I = ok and m or {glow = {}, skill = {}, have = {}} end
-- Another part, or nil while it is not there. Asked only when something happens, never while the scripts load.
local parts = {}
local function opt(name)
    if parts[name] == nil then
        local ok, m = pcall(require, name)
        parts[name] = ok and type(m) == "table" and m or false
        if not ok and not string.find(tostring(m), "there is no script '" .. name .. "'", 1, true) then game.log("ui needs " .. name .. ": " .. tostring(m)) end
    end
    return parts[name] or nil
end
UI.opt = opt
local Player, Snd, Hud
local function cue(p, name, volume) Snd = Snd or opt("sound") if Snd and Snd.cue then pcall(Snd.cue, name, p, volume) end end
UI.cue = cue

-- ---- words and pictures
function UI.num(n)
    local s = tostring(math.floor((n or 0) + 0.5))
    local head, body = string.match(s, "^(-?)(%d+)$")
    if not body then return s end
    body = string.gsub(string.reverse(body), "(%d%d%d)", "%1,")
    return head .. string.gsub(string.reverse(body), "^,", "")
end
function UI.time(s)
    s = math.max(0, math.ceil(s))
    if s <= 0 then return "at once" end
    if s < 60 then return s .. " s" end
    local m = math.floor(s / 60 + 0.5)
    if m < 60 then return m .. " min" end
    return m % 60 == 0 and m // 60 .. " h" or string.format("%d h %d min", m // 60, m % 60)
end
function UI.words(id) return (string.gsub(string.gsub(tostring(id), "_", " "), "^%l", string.upper)) end
UI.head = require("units").head
function UI.cut(text, n) text = tostring(text or "") return #text > n and UI.head(text, n - 2) .. ".." or text end
-- The picture of a Skill (an ActionData or its id), of a weapon, a piece of armor or an instance of either.
function UI.skill_icon(a)
    local s = a and I.skill[type(a) == "table" and a.id or a]
    return s and "i_s_" .. s[1] .. "_" .. s[2] or "i_s_fist_blunt"
end
function UI.skill_color(a) local s = a and I.skill[type(a) == "table" and a.id or a] return s and I.glow[s[2]] or C.dark end
function UI.gear_icon(it)
    if not it then return nil end
    local base = it.base or it.item or it
    if type(base) == "string" then local DB = require("db") base = DB.ref(base) or DB.by_id("weapons", base) or DB.by_id("armor", base) or DB.by_id("uniques", base) or it end
    for _, id in {base.art_id or "", base.id or "", base.shield_look or ""} do
        if I.have["w_" .. id] then return "i_w_" .. id end
        if I.have["a_" .. id] then return "i_a_" .. id end
    end
    return "i_o_" .. (({"main_hand", "helm", "gloves", "chest", "pants"})[base.slot and base.slot + 2 or 1] or "chest")
end
-- The picture of a weapon's own move, by the file the original keeps it in.
function UI.move_icon(a)
    local id = type(a) == "table" and (string.match(a._path or "", "([^/]+)$") or a.id) or a
    return I.have["v_" .. tostring(id)] and "i_v_" .. id or UI.skill_icon(a)
end
function UI.boss_icon(unit) return I.have["b_" .. tostring(unit)] and "i_b_" .. unit or "i_m_rank_boss" end

-- ---- values: only what changed goes to the engine
local function same(a, b)
    if a == b then return true end
    if type(a) ~= "table" or type(b) ~= "table" then return false end
    for k, v in a do if b[k] ~= v then return false end end
    for k in b do if a[k] == nil then return false end end
    return true
end
-- Shows `new` in place of what the player's window showed before.
local function send(p, new)
    local old = shown[p] or {}
    for k in old do if new[k] == nil then game.ui_set(p, k, nil) end end
    for k, v in new do if not same(old[k], v) then game.ui_set(p, k, v) end end
    shown[p] = new
end

-- ---- painters: view -> values, clicks
-- Only signs of the game's own font (Latin, « » × √ ◊ •): arrows, stars and locks are empty boxes in the real window.
local MARK = {up = {"+", C.up}, down = {"−", C.down}, lock = {"×", "#8A8490"}, shut = {"L", "#C9C2D2"}, on = {"√", C.gold}}
-- A text stands in the middle of its box; empty lines below push it up to the top.
local function top_of(text, letters, lines)
    if not text then return nil end
    local n = 0
    for _, l in string.split(text, "\n") do n += math.max(1, math.ceil(#l / letters)) end
    return n < lines and text .. string.rep("\n", lines - n) or text
end
local function tile(v, on, id, t)
    if not t then return end
    v[id .. "on"] = true
    v[id .. "r"] = t.on and C.pale or t.rim or "#4A3F33"
    v[id .. "b"] = t.bg or (t.on and "#3E3524" or C.stone)
    v[id] = {icon = t.icon or "", count = t.count, tip = t.tip and UI.cut(t.tip, 290) or "", dim = t.dim or false, left = t.left, on = false}
    if not t.icon then v[id .. "w"] = t.word or "" end
    if t.label then v[id .. "t"] = tostring(t.label) end
    if t.name then v[id .. "n"] = t.name end
    local m = t.mark and (MARK[t.mark] or {t.mark, t.mark_color or C.gold})
    if m then v[id .. "m"], v[id .. "mc"] = m[1], m[2] end
    on[id] = t.fn
end
local function button(v, on, id, text, color, bg, b)
    if not b then return end
    v[text], v[color], v[bg] = b.text, b.off and "#8A8078" or b.main and "#FFF4D0" or C.bone, b.off and C.deep or b.main and C.main or C.light
    on[id] = b.off and function(p) UI.say(p, type(b.off) == "string" and b.off or "Not now.", true) end or b.fn
end
local function card(v, on, c)
    if not c then return end
    v.c_name, v.c_col, v.c_sub, v.c_text, v.c_long = c.name or " ", c.color or C.pale, c.sub, top_of(c.text and UI.cut(c.text, 290), 46, 4), top_of(c.long and UI.cut(c.long, 290), 46, 12)
    if c.icon then v.c_pic, v.c_rim = {icon = c.icon}, c.rim or c.color or C.dark end
    for i, r in c.rows or {} do
        if i > 8 then break end
        v["c_k" .. i], v["c_n" .. i], v["c_nc" .. i] = tostring(r[1]), tostring(r[3] or r[2] or ""), (r[4] or 0) > 0 and C.up or (r[4] or 0) < 0 and C.down or C.bone
        if r[3] ~= nil and r[2] ~= nil then v["c_o" .. i] = tostring(r[2]) .. " >" end
    end
    for i, h in c.chips or {} do if i <= 3 then v["c_h" .. i], v["c_hc" .. i] = h[1], h[2] == false and C.down or h[2] == true and C.up or C.bone end end
    v.c_state, v.c_statec = c.state, c.bad and C.down or C.pale
    for i, b in c.buttons or {} do if i <= 4 then button(v, on, "c_b" .. i, "c_b" .. i, "c_bc" .. i, "c_bb" .. i, b) end end
end
-- A long list shows a page at a time.
local function page(v, on, s, list, n)
    local pages = math.max(1, math.ceil(#list / n))
    s.page = math.clamp(s.page or 1, 1, pages)
    if pages > 1 then
        v.pages = s.page .. " / " .. pages
        on.prev = function() s.page = (s.page - 2) % pages + 1 end
        on.next = function() s.page = s.page % pages + 1 end
    end
    return (s.page - 1) * n
end
local function pictures(count, side)
    return function(v, on, s, d)
        v.g_title, v.g_info, v.g_empty = d.heading, d.info, #(d.tiles or {}) == 0 and d.empty or nil
        local from = page(v, on, s, d.tiles or {}, count)
        for i = 1, count do tile(v, on, "t" .. i, (d.tiles or {})[from + i]) end
        for i = 1, side or 0 do tile(v, on, "a" .. i, (d.side or {})[i]) end
        v.a_title = d.side_title
        card(v, on, d.card)
    end
end
local paint = {grid = pictures(40), worn = pictures(30, 5)}
function paint.rows(v, on, s, d)
    v.g_title, v.g_empty = d.heading, #(d.rows or {}) == 0 and d.empty or nil
    local from = page(v, on, s, d.rows or {}, 8)
    for i = 1, 8 do
        local r, k = (d.rows or {})[from + i], "r" .. i
        if r then
            v[k .. "on"], v[k .. "e"], v[k .. "b"] = true, r.on and C.gold or "#4A3F33", r.head and "#1B1620" or r.on and "#3E3524" or C.stone
            v[k .. "i"], v[k .. "t"], v[k .. "tc"], v[k .. "n"] = r.icon, r.title, r.color or (r.dim and C.muted) or C.bone, r.note and tostring(r.note)
            if r.sub then v[k .. (r.bar and "s" or "w")] = UI.cut(r.sub, r.bar and 70 or 88) end
            if r.bar then v[k .. "v"], v[k .. "vc"] = math.max(0.0001, (r.bar[1] or 0) / math.max(1e-6, r.bar[2] or 1)), r.bar[3] or C.gold end
            local b = r.buttons or {}
            if b[1] then v[k .. "x"], on[k .. "x"] = b[1].text, b[1].fn end
            if b[2] then v[k .. "y"], on[k .. "y"] = b[2].text, b[2].fn end
            on[k] = r.fn
        end
    end
end
function paint.cards(v, on, s, d)
    v.g_title = d.heading
    for i, c in d.cards or {} do
        local k = "k" .. i
        v[k .. "on"], v[k .. "e"], v[k .. "b"] = true, c.on and C.pale or c.rim or C.dark, c.off and "#1E1A22" or C.stone
        v[k .. "i"], v[k .. "t"], v[k .. "s"] = c.icon, c.title, c.sub
        if c.minis then v[k .. "x"] = c.text and UI.cut(c.text, 200) else v[k .. "l"] = top_of(c.text and UI.cut(c.text, 290), 40, 5) end
        for j, m in c.minis or {} do if j <= 5 then v[k .. "p" .. j] = {icon = m.icon, tip = m.tip or "", dim = m.dim or false} if m.lit ~= nil then v[k .. "p" .. j .. "z"] = m.lit and "i_m_brazier_lit" or "i_m_brazier_cold" end end end
        on[k] = c.off and function(p) UI.say(p, type(c.off) == "string" and c.off or "Not now.", true) end or c.fn
    end
end
function paint.picks(v, on, s, d)
    v.g_title = d.heading
    for i, c in d.cards or {} do
        local k = #d.cards > 3 and "q" .. i or #d.cards == 3 and "k" .. i or #d.cards == 2 and "q" .. i + 1 or "k2"
        v[k .. "on"], v[k .. "e"], v[k .. "i"], v[k .. "t"], v[k .. "s"], v[k .. "x"] = true, c.rim or C.dark, c.icon, c.title, c.sub, c.text and UI.cut(c.text, 298)
        on[k] = c.fn
    end
    for i, b in d.buttons or {} do v["p_b" .. i], on["p_b" .. i] = b.text, b.fn end
end
-- Chains of two: roots in the upper row, what hangs from them below, capstones at the foot.
function paint.tree(v, on, s, d)
    v.g_title, v.tr_pts, v.tr_ptst = d.heading, d.points and d.points[2] > 0 and d.points[1] / d.points[2] or 0, d.points and string.format("%d of %d points spent", d.points[1], d.points[2]) or ""
    for i = 1, 9 do tile(v, on, "t" .. i, (d.tiles or {})[i]) end
    for i = 1, 3 do if (d.tiles or {})[i + 3] then v["ln" .. i] = (d.links or {})[i] and C.gold or "#4A3F33" end end
    card(v, on, d.card)
end
function paint.great(v, on, s, d)
    v.g_title = d.heading
    for b, br in d.branches or {} do
        v["gb" .. b], v["gbc" .. b], v["gm" .. b] = br.name, br.color, br.sub
        for i, t in br.tiles do tile(v, on, "t" .. (b - 1) * 6 + i, t) if i > 1 then v["ln" .. (b - 1) * 6 + i] = t.linked and br.color or "#4A3F33" end end
    end
    card(v, on, d.card)
end
function paint.realm(v, on, s, d)
    v.g_title = d.heading
    for i, l in d.lands or {} do v["land" .. i .. "t"], v["land" .. i .. "b"] = l.name, l.bg or "#241E2A" end
    for i = 1, 36 do tile(v, on, "t" .. i, (d.tiles or {})[i]) end
    card(v, on, d.card)
end
function paint.person(v, on, s, d)
    for i, t in d.side or {} do tile(v, on, "a" .. i, t) v["a" .. i .. "s"], v["a" .. i .. "c"] = t.sub, t.color or C.bone end
    for i, t in d.tiles or {} do tile(v, on, "b" .. i, t) end
    for i, g in d.groups or {} do
        local k, a, b = "q" .. i, {}, {}
        for _, r in g.rows do table.insert(a, tostring(r[1])) table.insert(b, tostring(r[2])) end
        v[k], v[k .. "k"], v[k .. "v"] = g.title, top_of(UI.cut(table.concat(a, "\n"), 290), 99, 9), top_of(UI.cut(table.concat(b, "\n"), 290), 99, 9)
    end
end
function paint.book(v, on, s, d)
    local from = page(v, on, s, d.list or {}, 14)
    for i = 1, 14 do
        local l, k = (d.list or {})[from + i], "l" .. i
        if l then v[k], v[k .. "c"], v[k .. "b"], on[k] = l.text, l.on and C.pale or l.head and C.gold or C.bone, l.on and "#5E4519" or l.head and "#1B1620" or C.stone, l.fn end
    end
    local b = d.body or {}
    v.b_i, v.b_t, v.b_s = b.icon, b.title, b.sub
    -- A paragraph a box: a value holds 300 letters.
    local n = 0
    for _, para in b.text or {} do
        local rest = para
        while rest ~= "" and n < 4 do
            local bit = rest
            if #rest > 290 then
                local at = 290
                while at > 200 and string.sub(rest, at, at) ~= " " do at -= 1 end
                bit = string.sub(rest, 1, at)
            end
            n += 1
            v["b_x" .. n] = top_of(bit, 78, 4)
            rest = string.sub(rest, #bit + 1)
        end
    end
end
function paint.ask(v, on, s, d)
    v.a_text = d.text
    for i, b in d.buttons or {} do button(v, on, "a_b" .. i, "a_b" .. i, "a_bc" .. i, "a_bb" .. i, b) end
end
function paint.read(v, on, s, d)
    paint.ask(v, on, s, d)
    v.a_text = nil
    local n = 0
    for _, line in string.split(d.text, "\n") do
        while line ~= "" and n < 8 do
            local at = #line
            if at > 160 then      -- cut after a sentence where there is one, else at a space
                local stop, word
                for i = 75, 160 do
                    if string.sub(line, i, i) == " " then
                        word = i
                        local c = string.sub(line, i - 1, i - 1)
                        if c == "." or c == ":" then stop = i end
                    end
                end
                at = stop or word or 160
            end
            n += 1
            v["a_l" .. n] = top_of(string.sub(line, 1, at), 84, 2)
            line = string.sub(line, at + 1)
        end
    end
end
function paint.summary(v, on, s, d)
    v.title_c, v.edge, v.sub, v.g_title, v.g_info = d.color or C.pale, d.color or C.dark, d.sub, d.heading, d.info
    for i, n in d.numbers or {} do if i <= 6 then v["n" .. i], v["n" .. i .. "k"] = tostring(n[2]), n[1] end end
    local tiles = d.tiles or {}
    local shift = math.max(0, (8 - #tiles) // 2)
    for i = 1, 16 - shift do tile(v, on, "t" .. i + shift, tiles[i]) end
    local k = #(d.buttons or {}) > 2 and "c_b" or "a_b"
    if #(d.buttons or {}) == 1 then button(v, on, "c_b2", "c_b2", "c_bc2", "c_bb2", d.buttons[1]) return end      -- one stands in the middle
    for i, b in d.buttons or {} do button(v, on, k .. i, k .. i, k .. "c" .. i, k .. "b" .. i, b) end
end
-- Screens with a layout of their own fill v and on by themselves: d.fill(v, on).
UI.paint, UI.tile, UI.card, UI.button = paint, tile, card, button

-- ---- the stack
local function lock(p, on) Player = Player or opt("player") if Player and Player.lock then pcall(Player.lock, p, on) end end
local function top(p) local st = stacks[p] return st and st[#st] end
function UI.name(p) local t = top(p) return t and t.name end
function UI.state(p) local t = top(p) return t and t.s end
function UI.is_open(p) return top(p) ~= nil end
function UI.redraw(p)
    local t = top(p)
    if not t or not t.mod.view then return end
    local ok, d = pcall(t.mod.view, p, t.s, t.args)
    if not ok then
        game.log("menu " .. t.name .. ": " .. tostring(d))
        d = {title = t.mod.title, empty = "This page is closed right now.", tiles = {}, rows = {}}
    end
    if t ~= top(p) then return end                -- the view closed itself
    d = d or {}
    local v, on, s = {}, {}, t.s
    v.title, v.crumb = d.title or t.mod.title or t.name, d.crumb or (#stacks[p] > 1 and "Esc: back" or "")
    v.hint = d.hint or (#stacks[p] > 1 and "Esc: back" or "Esc: close")
    if UI.header then UI.header(p, v) end
    for i, name in d.tabs or {} do
        local cur = i == (s.tab or 1)
        v["tab" .. i], v["tab" .. i .. "f"], v["tab" .. i .. "b"] = name, cur and C.pale or C.muted, cur and "#5E4519" or C.deep
        on["tab" .. i] = function() if s.tab ~= i then s.tab, s.page, s.sel, s.say = i, 1, nil, nil end end
    end
    if s.say then v.say, v.say_c = s.say, s.bad and C.down or C.pale end
    if paint[t.mod.screen] then paint[t.mod.screen](v, on, s, d) end
    if d.fill then d.fill(v, on) end
    clicks[p] = on
    send(p, v)
end
local function show(p)
    local t = top(p)
    if t then
        send(p, {})
        if t.mod.view then UI.redraw(p) end
        if top(p) == t then game.ui(p, t.mod.screen) end
    else
        send(p, {})
        clicks[p] = nil
        game.ui(p, "hud")
        if said[p] then game.ui_set(p, "say", said[p]) end
    end
end
function UI.register(name, mod) mods[name] = mod end
UI.menu = UI.register
function UI.has(name) return mods[name] ~= nil end
function UI.open(p, name, args)
    local mod = mods[name]
    if not mod or not game.entity(p) then return false end
    local st = stacks[p] or {}
    stacks[p] = st
    if #st == 0 then lock(p, true) game.ui_set(p, "say", nil) end
    for i, t in st do if t.name == name then for k = #st, i, -1 do table.remove(st, k) end break end end
    table.insert(st, {name = name, mod = mod, args = args, s = {tab = args and args.tab or 1}, at = game.time()})
    if mod.open then
        local ok, err = pcall(mod.open, p, args, top(p) and top(p).s)
        if not ok then game.log("menu " .. name .. ": " .. tostring(err)) end
    end
    cue(p, "ui_open")
    show(p)
    return true
end
-- Another page in place of the open one (its tabs): Esc goes back to where both came from.
function UI.swap(p, name, args)
    local st = stacks[p]
    if not st or not mods[name] then return UI.open(p, name, args) end
    if #st == 1 then
        st[1].name = ""
        UI.open(p, name, args)
        table.remove(st, 1)
    else table.remove(st) UI.open(p, name, args) end
    show(p)
end
-- One step back; nothing left: the game goes on.
function UI.back(p)
    local st = stacks[p]
    if not st or #st == 0 then return end
    local t = table.remove(st)
    if t.mod.close then pcall(t.mod.close, p, t.s) end
    if #st == 0 then stacks[p], closed[p] = nil, game.tick() lock(p, false) end
    cue(p, "ui_close")
    show(p)
end
function UI.close(p)
    local st = stacks[p]
    if not st then return end
    stacks[p] = nil
    for i = #st, 1, -1 do if st[i].mod.close then pcall(st[i].mod.close, p, st[i].s) end end
    if stacks[p] then return end
    lock(p, false)
    show(p)
end
function UI.say(p, text, bad)
    local t = top(p)
    if t then t.s.say, t.s.bad = text ~= "" and text or nil, bad or false else UI.toast(p, text, bad and "bad") end
end
-- What a part answered: "" or nil or true is fine (then `good` is said), words say why not.
function UI.did(p, answer, good)
    if answer == nil or answer == "" or answer == true then if good then UI.say(p, good) end cue(p, "ui_confirm") return true end
    UI.say(p, type(answer) == "string" and answer or "That can't be done now.", true)
    cue(p, "ui_error")
    return false
end

-- ---- small things over every screen
local KIND = {bad = C.down, good = C.up, gold = C.gold, boss = C.unique, built = C.up, level = C.gold, oath = C.pale, renown = C.pale}
local function show_toasts(p)
    local list = toasts[p] or {}
    for i = 1, 3 do
        local t = list[i]
        game.ui_set(p, "toast" .. i, t and t.text or nil)
        game.ui_set(p, "toast" .. i .. "c", t and t.color or nil)
    end
end
function UI.toast(p, text, kind)
    if not text or text == "" then return end
    if #text > 92 then                            -- a line holds 92 letters: the rest goes on the next
        local at = 92
        while at > 40 and string.sub(text, at, at) ~= " " do at -= 1 end
        if at > 40 then UI.toast(p, string.sub(text, 1, at - 1), kind) text = string.sub(text, at + 1) end
    end
    local list = toasts[p] or {}
    toasts[p] = list
    if list[#list] and list[#list].text == text then list[#list].till = game.time() + 4 return end
    if #list >= 3 then table.remove(list, 1) end
    table.insert(list, {text = UI.cut(text, 92), color = KIND[kind] or C.bone, till = game.time() + 3 + #text / 25})
    show_toasts(p)
end
-- UI.ask(p, title, text, {"Yes", "No"} or {{text, main = true}}, function(index) end)
function UI.ask(p, title, text, choices, fn)
    local rows = 0
    for _, line in string.split(text or "", "\n") do rows += math.max(1, math.ceil(#line / 62)) end
    return UI.open(p, rows > 5 and "read" or "ask", {title = title, text = text or "", choices = choices, fn = fn})
end
local function question(p, s, a)
    local buttons = {}
    for i, c in a.choices or {"Close"} do
        local t = type(c) == "table" and c or {text = c}
        table.insert(buttons, {text = t.text or t[1], main = t.main or (i == 1 and type(c) == "string"), off = t.off, fn = function() UI.back(p) if a.fn then a.fn(i) end end})
    end
    return {title = a.title, text = a.text, buttons = buttons}
end
UI.menu("ask", {screen = "ask", view = question})
UI.menu("read", {screen = "read", view = question})
function UI.interact(p, text)
    if said[p] == text then return end
    said[p] = text
    if not top(p) then game.ui_set(p, "say", text) end
end
function UI.guide(p, pos, text)
    local old = marks[p]
    if old and old.ring then game.unmark(old.ring) end
    marks[p] = pos and {pos = pos, text = text or "", ring = game.ring(pos, 1.6, {color = "#E8B84A", seconds = 0, size = 5, player = p})} or nil
    if not pos then game.ui_set(p, "guide", nil) end
end
-- North is up the screen.
local WAY = {[0] = "to the right", "down to the right", "down", "down to the left", "to the left", "up to the left", "up", "up to the right"}
local function guides()
    for p, m in marks do
        local e = game.entity(p)
        if e then
            local dx, dz = m.pos.x - e.pos.x, m.pos.z - e.pos.z
            local far = math.sqrt(dx * dx + dz * dz)
            game.ui_set(p, "guide", far < 3 and m.text or string.format("%s  %d m %s", m.text, math.floor(far), WAY[math.floor(math.atan2(dz, dx) / (math.pi / 4) + 0.5) % 8]))
        else marks[p] = nil end
    end
end

-- ---- events
function UI.click(p, id, screen, button_name, shift)
    local t = top(p)
    if not t or screen ~= t.mod.screen then return end
    if id == "close" and not (clicks[p] and clicks[p].close) then return UI.back(p) end
    if t.mod.click and not t.mod.view then return t.mod.click(p, id, button_name, shift) end
    local fn = clicks[p] and clicks[p][id]
    if not fn then return end
    t.s.say = nil
    cue(p, string.sub(id, 1, 3) == "tab" and "ui_tab" or "ui_click")
    local ok, err = pcall(fn, p, button_name, shift)
    if not ok then game.log("menu " .. t.name .. ", " .. id .. ": " .. tostring(err)) end
    if top(p) then UI.redraw(p) end
end
-- Esc with nothing open is the game's own menu; the other keys open their page and close it again.
local KEY = {character = "character", map = "map", order = "orders"}
local HOLDS = {title = true, picks = true, summary = true}          -- screens that wait for an answer: no close button, so no Esc either
function UI.action(p, which)
    if which ~= "menu" then return end
    -- With `own_menu` the engine hands every Esc to the game, also while a page is open: one step back then.
    local t = top(p)
    if not t then
        if (closed[p] or -9) < game.tick() - 3 then UI.open(p, "menu") end
    elseif not HOLDS[t.mod.screen] and (t.mod.screen ~= "creator" or (shown[p] or {}).can_close) then
        UI.click(p, "close", t.mod.screen, "left")
    end
end
function UI.control(p, name, down)
    local menu = down and KEY[name]
    if not menu then return end
    -- Out in a land the map is the land's own.
    local Lands = menu == "map" and opt("lands")
    local land = Lands and Lands.map(p)
    if land then
        if land.arena then return end
        menu = "map_" .. land.id
    end
    if UI.name(p) == menu then UI.close(p) elseif not top(p) and mods[menu] then UI.open(p, menu) end
end
function UI.join(p)
    stacks[p], shown[p], toasts[p], said[p] = nil, nil, nil, nil
    game.ui(p, "hud")
    if UI.welcome then UI.welcome(p) end
end
function UI.leave(p)
    for _, t in stacks[p] or {} do if t.mod.close then pcall(t.mod.close, p, t.s) end end
    stacks[p], shown[p], clicks[p], said[p], toasts[p], marks[p] = nil, nil, nil, nil, nil, nil
end
local n = 0
function UI.tick()
    n += 1
    if n % 6 ~= 0 then return end
    guides()
    local now = game.time()
    for p, list in toasts do
        if list[1] and list[1].till < now then table.remove(list, 1) show_toasts(p) end
        if #list == 0 then toasts[p] = nil end
    end
    for p, st in stacks do
        local t = st[#st]
        if t and t.mod.live and now - t.at >= t.mod.live then t.at = now UI.redraw(p) end
    end
end
for _, name in {"menu_play", "menu_hero", "menu_town", "menu_kingdom", "menu_gates", "menu_book"} do
    local ok, f = pcall(require, name)
    if ok and type(f) == "function" then
        local fine, err = pcall(f, UI)
        if not fine then game.log(name .. ": " .. tostring(err)) end
    elseif not string.find(tostring(f), "there is no script '" .. name .. "'", 1, true) then game.log(name .. ": " .. tostring(f)) end
end
return UI
