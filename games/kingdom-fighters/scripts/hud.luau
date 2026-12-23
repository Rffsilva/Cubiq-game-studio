-- world: none
-- The fight on the screen: gauges, Skills, boss, party, quest, the floor's map, big words. Reads the fighters; owns nothing of theirs.
-- Hud.boss(p, f or nil), Hud.set(p, key, value) with key: "map" ({w, h, cells = {color per cell or nil}, label}), "place", "goal", "note" ({title, sub, color, seconds}),
-- "cast" ({name, from, till} in game.time), "side" (up to 4 lines or {text, color}), "potions" ({health = n, mana = n}), or any value of the screen by its own name.
local Party = require("party")
local Hud = {}
local bosses, sets, timed, last, texts, combos = {}, {}, {}, {}, {}, {}
local UI, S, F, Player, Q, Book
local floor = math.floor

local function put(p, k, v)
    local t = last[p]
    if not t then t = {} last[p] = t end
    if t[k] ~= v then t[k] = v game.ui_set(p, k, v) end
end
local function part(v, max) return max and max > 0 and floor(math.clamp((v or 0) / max, 0, 1) * 500 + 0.5) / 500 or 0 end
local RANK = {[0] = "", "Champion", "Elite", "Boss"}
local GOOD, BAD = "#2F4A2C", "#5A2126"

function Hud.boss(p, f)
    if bosses[p] == f then return end
    bosses[p] = f
    if not f then for _, k in {"bo", "bo_r", "bo_s", "bo_m1", "bo_m2", "bo_m3", "bo_m4"} do put(p, k, nil) end end
end
local function note(p, v)
    if type(v) == "string" then v = {v} end
    put(p, "note", v and (v.title or v[1]))
    put(p, "note_s", v and (v.sub or v[2]))
    put(p, "note_c", v and (v.color or v[3] or "#F6E3A8"))
    if v then timed[p] = timed[p] or {} timed[p].note = game.time() + (v.seconds or 2.6) end
end
function Hud.note(p, title, sub, color, seconds) note(p, title and {title = title, sub = sub, color = color, seconds = seconds}) end
local MAP = {w = 14, h = 9}
local function map(p, m)
    put(p, "mm", m and true or nil)
    put(p, "mm_l", m and m.label)
    local w, h = m and (m.w or MAP.w) or 0, m and (m.h or MAP.h) or 0
    for i = 1, MAP.w * MAP.h do
        local x, y = (i - 1) % MAP.w, (i - 1) // MAP.w
        put(p, "mm" .. i, m and x < w and y < h and m.cells[y * w + x + 1] or nil)
    end
end
function Hud.set(p, key, v)
    if key == "map" then map(p, v)
    elseif key == "note" then note(p, v)
    elseif key == "place" then
        -- "Crypt, floor 1: Crypt II: the Champions' Hall" reads "Crypt 1: the Champions' Hall", as at the Gatekeeper's.
        local theme, floor, name = string.match(v or "", "^([^:,]+), floor (%d+): [^:]+: (.+)$")
        if theme then v = theme .. " " .. floor .. ": " .. name end
        if v and #v > 36 then v = string.match(v, "^[^:]+: (.+)$") or v end
        put(p, "where", v and UI.cut(v, 36))
    elseif key == "side" then
        for i = 1, 4 do
            local l = v and v[i]
            put(p, "side" .. i, l and (type(l) == "table" and l[1] or l) or nil)
            put(p, "side" .. i .. "c", l and (type(l) == "table" and l[2] or "#ECDFC4") or nil)
        end
    elseif key == "cast" or key == "potions" then sets[p] = sets[p] or {} sets[p][key] = v
    else put(p, key, v) end
end

-- What a slot holds: the action, its cost and when it is ready again.
local SLOTS = {"combo", "unique", "special1", "special2", "special3", "super"}
local function action_of(f, slot)
    local spec = f.spec or f
    if slot == "super" then return f.super or f.supers and f.supers[1] or spec.super or spec.supers and spec.supers[1] end
    if slot == "unique" then return f.unique or spec.unique end
    local n = tonumber(string.match(slot, "^special(%d)$"))
    if n then local list = f.specials or spec.specials return list and list[n] end
    return nil
end
local function ready_at(f, slot)
    if F.cooldown then return F.cooldown(f, slot) end
    return nil
end
local function skills(p, f)
    local DB, now = require("db"), game.time()
    for i, slot in SLOTS do
        local a = DB.ref(action_of(f, slot))
        local cost, color, icon, tip = nil, "#8FB8F0", nil, ""
        local short = false
        if slot == "combo" then
            icon = UI.gear_icon(f.weapon) or "i_v_fist_light"
        elseif a then
            icon, tip = slot == "unique" and (UI.move_icon and UI.move_icon(a) or UI.skill_icon(a)) or UI.skill_icon(a), a.display_name or ""
            if slot == "super" then
                local bars = math.max(1, a.super_cost or 1)
                cost, color, short = bars .. " bar" .. (bars > 1 and "s" or ""), "#E8B84A", (f.sg or 0) < bars * 100
            elseif slot == "unique" then
                local n = F.stamina_cost and F.stamina_cost(f, slot) or a.stamina_cost
                if n and n > 0 then cost, color, short = tostring(floor(n)), "#A8D088", (f.stamina or 0) < n end
            else
                local n = F.mana_cost and F.mana_cost(f, a, slot) or a.mana_cost or 0
                if n > 0 then cost, short = tostring(floor(n)), (f.mana or 0) < n end
            end
        end
        local till, long = ready_at(f, slot)
        if till and till <= now then till, long = nil, nil end
        local key = (icon or "") .. tostring(short) .. (till and floor(till * 3 + 0.5) or "")
        local k = "k" .. i
        if (last[p] or {})["s" .. k] ~= key then
            last[p]["s" .. k] = key
            game.ui_set(p, k, {icon = icon or "", dim = short, tip = tip, cooldown_until = till, cooldown_for = till and long or nil})
        end
        put(p, k .. "r", f.act and f.act.slot == slot and "#F6E3A8" or a and UI.skill_color(a) or slot == "combo" and "#8C6A2C" or "#38303F")
        put(p, k .. "c", cost)
        put(p, k .. "cc", short and "#E0605C" or color)
    end
end
local function buffs(p, f)
    local list, now = {}, game.time()
    for id, b in f.buffs or {} do table.insert(list, {id = tostring(id), b = b.b or b, left = b.left, n = b.n or b.stacks}) end
    table.sort(list, function(a, b) return a.id < b.id end)
    for i = 1, 10 do
        local x, k = list[i], "bu" .. i
        -- A second is fine enough: the player's own screen runs the sweep.
        local secs = x and x.left and x.left < 60 * 600 and x.left / 60 or nil
        local key = x and x.id .. ":" .. (secs and floor(now + secs + 0.5) or "") .. ":" .. tostring(x.n) or ""
        if (last[p] or {})["s" .. k] ~= key then
            local was = last[p]["s" .. k]
            local whole = secs
            if was and x and string.match(was, "^[^:]*") == x.id and last[p]["l" .. k] then whole = math.max(secs or 0, last[p]["l" .. k]) end
            last[p]["s" .. k], last[p]["l" .. k] = key, whole
            local bad = x and (x.b.is_debuff or x.b.debuff or UI.is_status(x.id))
            game.ui_set(p, k, x and {icon = UI.buff_icon(x.id, x.b), count = x.n, tip = x.b.display_name or "", cooldown_until = secs and now + secs or nil, cooldown_for = whole} or nil)
            game.ui_set(p, k .. "b", x and (bad and BAD or GOOD) or nil)
        end
    end
end
local function gauges(p, f)
    put(p, "v_h", part(f.hp, f.max_hp))
    put(p, "v_hc", f.hp < f.max_hp * 0.25 and "#E0343C" or "#B8323A")
    put(p, "v_ht", string.format("%d / %d", math.ceil(f.hp), f.max_hp))
    local barrier = f.barrier or 0
    put(p, "v_b", barrier > 0 and part(barrier, f.max_barrier or f.max_hp) or nil)
    put(p, "v_m", part(f.mana, f.max_mana))
    put(p, "v_mt", string.format("%d", floor(f.mana or 0)))
    put(p, "v_s", part(f.stamina, f.max_stamina))
    put(p, "v_st", string.format("%d", floor(f.stamina or 0)))
    for i = 1, 3 do
        local g = part((f.sg or 0) - (i - 1) * 100, 100)
        put(p, "v_g" .. i, g)
        put(p, "v_gc" .. i, g >= 1 and "#E8B84A" or "#8C6A2C")
    end
    put(p, "v_gt", "Super " .. floor((f.sg or 0) / 100) .. " / " .. floor((f.max_sg or 300) / 100))
end
local function potions(p, f)
    local have = (sets[p] and sets[p].potions) or f.potions or {}
    for i, id in {"health", "mana"} do
        local n = have[id] or 0
        local key = "s" .. "po" .. i
        if (last[p] or {})[key] ~= n then last[p][key] = n game.ui_set(p, "po" .. i, {icon = "i_l_potion_" .. id, count = n, dim = n <= 0}) end
        put(p, "po" .. i .. "k", n > 0 and "x" .. n or "none")
    end
end
local function boss(p, b)
    if b.gone or b.dead or (b.hp or 0) <= 0 then return Hud.boss(p, nil) end
    put(p, "bo", b.name or UI.words(b.unit or "Boss"))
    put(p, "bo_h", part(b.hp, b.max_hp))
    local phase, phases = b.phase, b.phases
    put(p, "bo_r", phase and phases and "Phase " .. phase .. " / " .. phases or b.level and "Level " .. b.level or "")
    put(p, "bo_c", (phase or 1) > 1 and "#FF8A3D" or "#B3A894")
    put(p, "bo_s", b.max_poise and b.max_poise > 0 and part(b.poise, b.max_poise) or nil)
    for i = 1, 4 do put(p, "bo_m" .. i, phases == 5 and true or nil) end
end
local function party(p)
    local i = 0
    for _, m in Party.of(p).members do
        if m ~= p and i < 3 then
            i += 1
            local f, k = F and F.of and F.of(m), "pm" .. i
            local e = game.entity(m)
            put(p, k, f and string.format("%s  %d", UI.cut(f.name, 18), f.level or 1) or e and e.name or "...")
            put(p, k .. "c", f and f.dead and "#E0605C" or "#ECDFC4")
            put(p, k .. "h", f and part(f.hp, f.max_hp) or 0)
            put(p, k .. "m", f and part(f.mana, f.max_mana) or 0)
        end
    end
    for j = i + 1, 3 do put(p, "pm" .. j, nil) end
end
local function person(p)
    local c = S and S.char and S.char(p)
    if not c then return end
    local a = S.account and S.account(p)
    put(p, "pl_n", UI.cut(c.name, 22))
    put(p, "pl_x", "Level " .. c.level)
    local have, need = c.xp or 0, UI.xp_need(c.level)
    put(p, "pl_xp", need and need > 0 and part(have, need) or need and 1 or 0)
    put(p, "pl_g", UI.short(a and (a.gold or a.wallet and a.wallet.gold) or 0))
    if Q and Q.tracked then
        local ok, t = pcall(Q.tracked, p)
        t = ok and t or nil
        put(p, "q_t", t and UI.cut(t.title or t.name, 34) or nil)
        put(p, "q_s", t and UI.cut((t.need or 1) > 1 and string.format("%d / %d  %s", t.have or 0, t.need, t.hint or t.text or "") or t.hint or t.text or "", 78) or nil)
    end
end
local n = 0
function Hud.tick()
    n += 1
    if not UI then return end
    local now = game.time()
    for _, p in game.players() do
        last[p] = last[p] or {}
        local t = timed[p]
        if t and t.note and t.note < now then t.note = nil note(p, nil) end
        if (n + p) % 3 == 0 and not UI.is_open(p) then
            local f = Player and Player.fighter and Player.fighter(p) or F and F.of and F.of(p)
            local on = f and Hud.fights(p, f)
            put(p, "fight", on and true or nil)
            if on then
                gauges(p, f)
                skills(p, f)
                potions(p, f)
            elseif last[p].k6cc then
                -- Costs, Barrier and cast stand on the screen by themselves: they go with the bar.
                for i = 1, 6 do put(p, "k" .. i .. "c", nil) end
                put(p, "v_b", nil)
                Hud.set(p, "cast", nil)
                last[p].k6cc = nil
            end
            if f then buffs(p, f) end
            local cast = sets[p] and sets[p].cast
            if cast and cast.till > now then
                put(p, "cast", part(now - cast.from, cast.till - cast.from))
                put(p, "cast_t", cast.name)
            elseif (last[p]).cast_t then put(p, "cast_t", nil) end
            local c = combos[p]
            if c and c.till < now then combos[p] = nil put(p, "combo", nil) end
            if bosses[p] then boss(p, bosses[p]) end
        end
        if (n + p) % 15 == 0 then person(p) party(p) end
    end
end
-- The courtyard shows no fight: name, gold and level only.
function Hud.fights(p)
    local Go = require("go")
    local place = Go.place(p)
    return (last[p] and last[p].always) or (place ~= nil and place ~= "castle" and place ~= "title")
end
function Hud.start()
    UI, S, F, Player, Q, Book = require("ui"), nil, nil, nil, nil, nil
    S, F, Player, Q = UI.opt("sheet"), UI.opt("fight"), UI.opt("player"), UI.opt("quests")
    if not (F and F.on) then return end
    F.on("hit", function(h)
        local p = h.src and (h.src.owner or h.src.id)
        if not p or not last[p] or h.src == h.target then return end
        local c = combos[p] or {n = 0, damage = 0}
        combos[p] = c
        c.n, c.damage, c.till = c.n + 1, c.damage + (h.damage or 0), game.time() + 2.2
        if c.n >= 2 then put(p, "combo", c.n .. " hits") put(p, "combo_s", floor(c.damage + 0.5) .. " damage") end
    end)
    F.on("cast", function(f, act)
        local p = f.id
        local a = act and (act.a or act)
        if last[p] and a and (a.startup or 0) >= 30 then Hud.set(p, "cast", {name = a.display_name or "", from = game.time(), till = game.time() + a.startup / 60}) end
    end)
    F.on("interrupted", function(f) if last[f.id] then Hud.set(f.id, "cast", nil) end end)
end
function Hud.join(p) last[p], sets[p], timed[p], bosses[p], combos[p] = {}, nil, nil, nil, nil end
function Hud.leave(p) last[p], sets[p], timed[p], bosses[p], combos[p] = nil, nil, nil, nil, nil end
return Hud
