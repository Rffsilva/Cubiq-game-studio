-- world: none
-- Hands-on work at the castle's yards: a stroke every two seconds, a press while the ring is bright makes it a clean one.
-- Strokes are paid by the Kingdom (realm) every 20 seconds and when the work ends; trade XP belongs to the player.
local C = require("realm_rules")
local R = require("realm")
local Store = require("store")
local L = require("castle_layout")
local Trades = {}
local T = C.trade
local STROKE, OPEN, CLOSE = 60, 42, 54          -- game ticks: one stroke, the bright part of it
local LEAVE = 0.9                               -- metres from where the work began
local XP, work, last = {}, {}, {}               -- player -> {trade = xp} / the session / where and when they last worked
local mods = {}
local function call(name, fn, ...)
    if mods[name] == nil then local ok, m = pcall(require, name) mods[name] = ok and type(m) == "table" and m or false end
    local m = mods[name]
    if m and m[fn] then
        local ok, a = pcall(m[fn], ...)
        if ok then return a end
        game.log("trades " .. name .. "." .. fn .. ": " .. tostring(a))
    end
    return nil
end
local function toast(p, text, kind) call("ui", "toast", p, text, kind or "good") end
local function bump(p, what, n) call("quests", "bump", p, what, n or 1) end
-- How each yard's work looks and sounds.
local LOOK = {
    work_farm = {clip = "swing_2", cue = "work_farm", spark = "dust"}, work_lumber = {clip = "swing_2", cue = "work_lumber", spark = "debris"},
    work_quarry = {clip = "swing_3", cue = "work_quarry", spark = "sparks"}, work_build = {clip = "swing_1", cue = "work_lumber", spark = "dust"},
    hearth = {clip = "cast", cue = "potion", spark = "smoke"}, work_pond = {clip = "shoot", cue = "goods", spark = "splash"},
    work_stall = {clip = "cast", cue = "gold"}, work_bench = {clip = "swing_1", cue = "work_smith", spark = "sparks"}, work_forge = {clip = "swing_3", cue = "work_smith", spark = "sparks"},
}
local VERB = {work_farm = "Threshing", work_lumber = "Chopping", work_quarry = "Cutting stone", work_build = "Building", hearth = "Cooking", work_pond = "Fishing", work_stall = "Minding the stall", work_bench = "Making siege kits", work_forge = "Tempering steel"}
local BLOCKED = {rack = "The stores are full.", goods = "The Kingdom lacks the goods for this.", idle = "No order is being built. Give one at the castle table."}
local FULL = {hearth = "The long table is full.", work_bench = "The kit rack is full.", work_forge = "The steel rack is full."}

function Trades.is_yard(id) return C.yard(id) ~= nil end
local function xp_of(p, trade) return XP[p] and XP[p][trade] or 0 end
function Trades.level(p, trade) return C.trade_level(xp_of(p, trade)) end
function Trades.working(p) return work[p] ~= nil and work[p].yard or nil end
local function trade_of(yard) return C.yard(yard).trade end
local function friends(p, yard)
    local n, now = 0, game.time()
    for q, w in last do if q ~= p and w.yard == yard and now - w.at <= 60 then n += 1 end end
    return math.min(n, 3)
end
local function rate(hour, what)
    local minute = math.floor(hour / 60)
    return "about " .. C.commas(minute > 0 and minute or math.floor(hour)) .. " " .. what .. (minute > 0 and " a minute" or " an hour")
end
-- One line: what this yard pays now.
function Trades.plate(p, yard)
    local s, trade = R.state(), trade_of(yard)
    local lv = Trades.level(p, trade)
    local mult = C.multiplier(lv, friends(p, yard)) / 100
    local pay
    if yard == "hearth" then
        local pot = s.pot
        pay = "pot " .. (pot and pot.filled * 100 // C.pot_full or 0) .. "%, " .. T.dishes[pot and pot.dish or "stew"].name
    elseif yard == "work_stall" then
        local X = require("realm_state")
        local towns = X.towns(s)
        pay = rate((T.merchant_base_per_hour + T.merchant_per_town_per_hour * towns) * mult, "gold") .. " (" .. towns .. (towns == 1 and " town)" or " towns)")
    elseif yard == "work_bench" then pay = "siege kit " .. s.bench_fill * 100 // C.kit_full .. "% (" .. s.siege_kits .. "/" .. T.siege_kit_cap .. " kits)"
    elseif yard == "work_forge" then pay = "tempered steel " .. s.forge_fill * 100 // C.steel_full .. "% (" .. s.tempered .. "/" .. T.tempered_cap .. " bars)"
    elseif yard == "work_build" then pay = #s.queue == 0 and "no order is being built" or "takes time off the order"
    else
        local good = C.good_of(yard)
        pay = rate(C.field_cart(good, require("realm_state").yard_level(s, yard)) * mult * 60 / T.field_minutes, good)
    end
    return C.title(trade) .. " " .. lv .. "  -  " .. pay
end
-- Everything the trades page shows.
local WHERE = {field_hand = "Threshing floor, woodyard and stoneyard: food, timber and stone for the stores.", builder = "The scaffold: time off the order being built.", cook = "The hearth: food becomes feasts for the long table.",
    angler = "The fish pond: food for the stores.", merchant = "The stall in the Market: gold for the treasury, more with every market town.", armourer = "The bench: siege kits for the army.", smith = "The forge: tempered steel for the Celestial Blacksmith."}
local PAYS = {gold = "gold", cart = "goods", xp = "XP", renown = "Renown"}
function Trades.page(p)
    local out = {trades = {}, dishes = {}, yards = {}, shift = false, feasts = R.state().feasts, pot = R.state().pot, fed = R.fed(p), kits = R.state().siege_kits, steel = R.state().tempered, week = R.page_week()}
    for _, id in C.TRADES do
        local into, need = C.trade_progress(xp_of(p, id))
        table.insert(out.trades, {id = id, name = C.title(id), level = Trades.level(p, id), max = T.max_level, have = into, need = need, text = WHERE[id], now = work[p] ~= nil and trade_of(work[p].yard) == id})
    end
    for _, id in C.YARDS do table.insert(out.yards, {id = id, name = C.yard(id).name, trade = trade_of(id), line = Trades.plate(p, id)}) end
    local cook = Trades.level(p, "cook")
    for _, id in C.DISHES do local d = T.dishes[id] table.insert(out.dishes, {id = id, name = d.name, kind = d.kind, percent = d.percent, level = d.level, locked = d.level > cook, on = R.state().pot and R.state().pot.dish == id, text = "The next run pays " .. d.percent .. "% more " .. (PAYS[d.kind] or d.kind) .. "."}) end
    local r = R.state().work[R.member(p)]
    if r and r.shift then out.shift = {yard = r.shift.yard, name = C.yard(r.shift.yard).name, since = R.now() - r.shift.start, left = math.max(r.shift.stop - R.now(), 0)} end
    return out
end
local function save(p) if XP[p] then Store.save(p, "trades", XP[p]) end end
local function told(p, yard, out)
    local trade, bits = trade_of(yard), {}
    local before = Trades.level(p, trade)
    if XP[p] then XP[p][trade] = xp_of(p, trade) + out.xp end
    if out.goods > 0 then table.insert(bits, "+" .. C.commas(out.goods) .. " " .. out.good) end
    if out.gold > 0 then table.insert(bits, "+" .. C.commas(out.gold) .. " gold") end
    if out.seconds > 0 then table.insert(bits, "-" .. (out.seconds < 60 and math.floor(out.seconds) .. " s" or C.time_text(out.seconds)) .. " off the order") end
    if out.kits > 0 then table.insert(bits, "+" .. out.kits .. (out.kits == 1 and " siege kit" or " siege kits")) end
    if out.steel > 0 then table.insert(bits, "+" .. out.steel .. " tempered steel") end
    if out.feasts > 0 then table.insert(bits, "a feast is set") end
    if out.xp > 0 then table.insert(bits, "+" .. out.xp .. " trade XP") end
    if #bits > 0 then toast(p, table.concat(bits, "  "), "good") end
    if Trades.level(p, trade) > before then
        toast(p, C.title(trade) .. " level " .. Trades.level(p, trade), "level")
        call("sound", "cue", "level_up", p)
    end
    save(p)
    R.changed()
end
local function flush(p, w)
    if w.strokes == 0 then return end
    local n, clean = w.strokes, w.clean
    w.strokes, w.clean, w.since = 0, 0, game.time()
    local others = friends(p, w.yard)
    local out = require("realm_state").work(R.state(), R.member(p), R.who(p), w.yard, n, clean, Trades.level(p, trade_of(w.yard)), others, R.now())
    bump(p, "work_strokes", n)
    -- The friends' quest asks for a friend in the courtyard, at whatever they do; `others` (the pay) counts hands at this yard.
    for _, q in game.players() do if q ~= p and call("go", "place", q) == "castle" then bump(p, "party_work") break end end
    told(p, w.yard, out)
end
local function ring_off(w) if w.ring then game.unmark(w.ring) w.ring = nil end end
local function away(p) call("player", "lock", p, false) call("ui", "interact", p, nil) end
function Trades.stop(p, why)
    local w = work[p]
    if not w then return end
    work[p] = nil
    ring_off(w)
    flush(p, w)
    if game.entity(p) then away(p) if why and why ~= "" then toast(p, why, "bad") end end
end
-- p begins at the yard; false and a reason when there is nothing to do there.
function Trades.start(p, yard)
    if work[p] or not C.yard(yard) then return false end
    local e = game.entity(p)
    if not e then return false end
    Trades.end_shift(p)
    local why = require("realm_state").blocked(R.state(), R.member(p), yard)
    if why ~= "" then toast(p, why == "rack" and FULL[yard] or BLOCKED[why], "bad") return false, why end
    work[p] = {yard = yard, tick = 0, strokes = 0, clean = 0, since = game.time(), at = e.pos, all = 0, all_clean = 0, miss = 0}
    call("player", "lock", p, true)
    local s = L.spots[yard]
    local aim = {work_farm = {-26, -21}, work_lumber = {-22.6, -14.9}, work_quarry = {-38, -11.2}, work_build = {-29, -10.5}, hearth = {-39.8, -17}, work_pond = {-19, -23}, work_stall = {45.6, 8.4}, work_bench = {-21.8, -7.5}, work_forge = {-39.4, -6}}
    local a = aim[yard] or {s.x, s.z - 1}
    local f, to = call("fight", "of", p), {x = a[1], y = 0, z = a[2]}
    if f then call("fight", "face", f, to) else game.move(p, e.pos, math.deg(math.atan2(a[2] - e.pos.z, a[1] - e.pos.x))) end
    work[p].body, work[p].dir = call("player", "body", p) or p, to
    toast(p, C.yard(yard).name .. "  -  " .. Trades.plate(p, yard), "note")
    return true
end
-- Leave a hand: the fighter's stand-in works on for up to eight hours of play at a tenth of the pay.
function Trades.start_shift(p, yard)
    Trades.stop(p)
    require("realm_state").shift_start(R.state(), R.member(p), R.who(p), yard, R.now(), Trades.level(p, trade_of(yard)))
    toast(p, "A hand stays at " .. string.lower(C.yard(yard).name) .. ": " .. T.shift_percent .. "% of the pay, up to " .. C.time_text(T.shift_max_seconds) .. ".", "good")
    R.changed()
end
function Trades.end_shift(p)
    local r = R.state().work[R.member(p)]
    if not (r and r.shift) then return end
    local yard = r.shift.yard
    local out = require("realm_state").shift_settle(R.state(), R.member(p), R.who(p), R.now(), Trades.level(p, trade_of(yard)), true)
    if out then told(p, yard, out) end
    R.changed()
end
-- The dish of the next pot: "" or why not.
function Trades.dish(p, dish)
    local why = require("realm_state").pick_dish(R.state(), dish, Trades.level(p, "cook"), R.who(p))
    if why == "" then R.changed() end
    return why
end
function Trades.cycle_dish(p)
    local open, now = {}, R.state().pot and R.state().pot.dish or "stew"
    for _, d in C.DISHES do if T.dishes[d].level <= Trades.level(p, "cook") then table.insert(open, d) end end
    local dish = open[(table.find(open, now) or 0) % #open + 1]
    local why = Trades.dish(p, dish)
    toast(p, why == "" and "Dish: " .. T.dishes[dish].name or why, why == "" and "good" or "bad")
end

local function hint(p, w)
    local n = 12
    local fill, bar = math.round(w.tick / STROKE * n), ""
    local a, b = math.round(OPEN / STROKE * n), math.round(CLOSE / STROKE * n)
    for i = 0, n - 1 do
        local bright = i >= a and i < b
        bar ..= i < fill and (bright and "#" or "=") or (bright and "o" or "-")
    end
    local say = w.good and "clean!" or w.miss > 0 and (w.late and "too late" or "too early") or w.tick >= OPEN and w.tick < CLOSE and "PRESS NOW" or "press X in the bright part"
    call("ui", "interact", p, VERB[w.yard] .. "  [" .. bar .. "]  " .. say .. (w.yard == "hearth" and "   Q: dish" or "") .. "   K: leave a hand")
end
local function press(p, w)
    if w.tick >= OPEN and w.tick < CLOSE then
        if not w.good then
            w.good = true
            call("sound", "cue", "ui_confirm", p)
            game.ring(p, 1.4, {color = "#ffe08a", seconds = 0.3, to_radius = 2})
        end
    else w.miss, w.late = 8, w.tick >= CLOSE end
end
function Trades.control(p, name, down)
    local w = work[p]
    if not w or not down then return end
    if call("ui", "is_open", p) then return end
    if name == "combo" or name == "use" then if w.tick > 2 or w.all > 0 then press(p, w) end
    elseif name == "special1" and w.yard == "hearth" then Trades.cycle_dish(p)
    elseif name == "unique" then Trades.start_shift(p, w.yard)
    elseif name == "dodge" then Trades.stop(p) end
end
local slow = 0
function Trades.tick(dt)
    for p, w in work do
        local e, m = game.entity(p), game.motion(p)
        if not e then work[p] = nil continue end
        local dx, dz = e.pos.x - w.at.x, e.pos.z - w.at.z
        if m and m.walking and math.abs(m.walking.x) + math.abs(m.walking.z) > 0.2 or dx * dx + dz * dz > LEAVE * LEAVE then Trades.stop(p) continue end
        if w.miss > 0 then w.miss -= 1 end
        local look = LOOK[w.yard]
        if w.tick == 0 then
            ring_off(w)
            w.ring = game.ring(p, 1.9, {color = "#8fb8ff", to_radius = 0.7, seconds = STROKE / 30, player = p})
        elseif w.tick == OPEN then game.ring(p, 1.1, {color = "#ffd34d", seconds = (CLOSE - OPEN) / 30, player = p})
        elseif w.tick == STROKE - 14 then pcall(game.play, w.body, look.clip, {once = true, over = "torso"}) end
        w.tick += 1
        if w.tick % 3 == 0 then hint(p, w) end
        if w.tick >= STROKE then
            w.tick = 0
            w.strokes += 1
            w.all += 1
            if w.good then w.clean += 1 w.all_clean += 1 end
            if look.spark then game.effect(look.spark, {x = (e.pos.x + w.dir.x) / 2, y = 0.9, z = (e.pos.z + w.dir.z) / 2}, {x = 0, y = 1, z = 0}) end
            if w.good then game.float_text(p, "clean", {color = "#ffe08a", player = p}) end
            call("sound", "cue", look.cue, e.pos)
            w.good = nil
            last[p] = {yard = w.yard, at = game.time()}
            if game.time() - w.since >= T.report_seconds then
                flush(p, w)
                local why = require("realm_state").blocked(R.state(), R.member(p), w.yard)
                if why ~= "" then Trades.stop(p, why == "rack" and FULL[w.yard] or BLOCKED[why]) end
            end
        end
    end
    slow += dt
    if slow >= 60 then                          -- hands left at a yard are paid each minute
        slow = 0
        for _, p in game.players() do
            local r = R.state().work[R.member(p)]
            if r and r.shift then
                local yard = r.shift.yard
                local out = require("realm_state").shift_settle(R.state(), R.member(p), R.who(p), R.now(), Trades.level(p, trade_of(yard)), false)
                if out and XP[p] then XP[p][trade_of(yard)] = xp_of(p, trade_of(yard)) + out.xp save(p) end
            end
        end
    end
end
function Trades.join(p) XP[p] = Store.load(p, "trades") or {} end
function Trades.leave(p)
    local w = work[p]
    if w then ring_off(w) flush(p, w) end
    work[p], last[p], XP[p] = nil, nil, nil
end
return Trades
