-- world: none
-- The ways out: the dungeon gate with the Deep, the six lands of the Open World, the Survive door.
return function(UI)
local C = UI.C
local opt = UI.opt
local Go = require("go")
local DB = require("db")
local Party = require("party")
local THEMES = {"crypt", "graveyard", "warcamp", "troll_caverns", "ember_forge", "dragons_roost"}
local RANK = {grunt = "i_m_rank_grunt", champion = "i_m_rank_champion", elite = "i_m_rank_elite", fighter = "i_m_rank_fighter", boss = "i_m_rank_boss"}
local function me(p) local S = opt("sheet") return S and S.char(p) end
local function theme(id)
    local t = DB.get("dungeons/themes/" .. id)
    return t, t.name or UI.words(id)
end
local function out(p, place, opts)
    if Party.of(p).leader ~= p then UI.say(p, "The leader of your party opens the doors.", true) return end
    UI.close(p)
    local D = place == "dungeon" and opt("dungeon")
    if D then D.go(p, opts) elseif not Go.to(p, place, opts) then UI.toast(p, "The way is shut.", "bad") end
end
local function party_line(p) local n = Party.of(p).size return n > 1 and "You go as a party of " .. n .. "." or "Esc, Party: take friends along." end

-- ---- the Descent
-- A dungeon has three floors, made of the levels its data names in floor_levels.
local function levels(t)
    local out = {}
    for _, n in t.floor_levels do table.insert(out, {ref = t.levels[n], line = t.gatekeeper_lines[n]}) end
    return out
end
local function floors(c, id) return c and c.floors[id] or 0 end
local function open_theme(c, i) return i == 1 or floors(c, THEMES[i - 1]) >= #levels(DB.get("dungeons/themes/" .. THEMES[i - 1])) end
local DEEP = DB.get("dungeons/deep_config")
local GATE = {"Dungeons", "The Deep"}
local function gate_tabs(p) return function(_, on) on.tab1 = function() UI.swap(p, "dungeons") end on.tab2 = function() UI.swap(p, "deep") end end end
UI.menu("dungeons", {screen = "cards", title = "The Descent", open = function(p, a) if a and a.tab == 2 then game.after(0, function() if UI.name(p) == "dungeons" then UI.swap(p, "deep") end end) end end, view = function(p)
    local c, cards = me(p), {}
    for i, id in THEMES do
        local t, name = theme(id)
        local open, done, minis = open_theme(c, i), floors(c, id), {}
        for _, b in t.bosses do table.insert(minis, {icon = UI.boss_icon(b), tip = UI.words(string.gsub(b, "^%a+_", "")), dim = not open}) end
        local _, before = theme(THEMES[math.max(1, i - 1)])
        cards[i] = {icon = "i_m_dungeon_" .. id, title = name, sub = "Levels " .. t.recommended_levels.x .. " to " .. t.recommended_levels.y, minis = minis, text = open and done .. " of " .. #levels(t) .. " floors cleared" or "Opens when the " .. before .. " is cleared.",
            rim = open and (done >= #levels(t) and C.gold or C.up) or nil, off = not open and "Opens when the " .. before .. " is cleared." or nil, fn = function() UI.open(p, "floors", {theme = id}) end}
    end
    return {tabs = GATE, cards = cards, heading = "Six dungeons, one below the other. " .. party_line(p), fill = gate_tabs(p)}
end})
UI.menu("floors", {screen = "cards", title = "The Descent", view = function(p, s, a)
    local c, cards = me(p), {}
    local t, name = theme(a.theme)
    local done = floors(c, a.theme)
    for i, f in levels(t) do
        local lv = DB.ref(f.ref)
        local open, minis = i <= done + 1, {}
        for _, r in {"grunt", "champion", "elite"} do if (lv.rank_weights and lv.rank_weights[r] or r == "grunt" and 1 or 0) > 0 then table.insert(minis, {icon = RANK[r], tip = UI.words(r), dim = not open}) end end
        table.insert(minis, {icon = RANK[lv.end_rank or "champion"], tip = "At the end: " .. UI.words(lv.end_rank or "champion"), dim = not open})
        if lv.boss_room then table.insert(minis, {icon = "i_m_rank_boss", tip = "A boss waits past the chest", dim = not open}) end
        cards[i] = {icon = "i_m_dungeon_" .. a.theme, title = string.match(lv.name or "", ":%s*(.+)$") and string.gsub(string.match(lv.name, ":%s*(.+)$"), "^%l", string.upper) or name, sub = "Floor " .. i .. (i <= done and " · cleared" or ""), minis = minis, text = open and f.line or "Clear floor " .. i - 1 .. " first.", rim = open and (i <= done and C.gold or C.up) or nil, on = i == done + 1,
            off = not open and "Clear floor " .. i - 1 .. " first." or nil, fn = function() out(p, "dungeon", {theme = a.theme, floor = i}) end}
    end
    return {title = name, cards = cards, heading = "Click a floor to go down. " .. party_line(p)}
end})
UI.menu("deep", {screen = "grid", title = "The Descent", open = function(_, _, s) s.tab = 2 end, view = function(p, s)
    local c, tiles = me(p), {}
    local D = opt("dungeon")
    local d = c and D and D.page(p).deep or {open = false, depth = 0, best = 0, weekly = {}}
    local open, top, best = d.open, d.depth, d.best
    s.sel = s.sel or math.max(1, top)
    for d = 1, DEEP.last_depth do
        tiles[d] = {icon = "i_m_hourglass", label = d < 10 and "Depth " .. d or tostring(d), dim = d > top, mark = d <= best and "on" or d > top and "shut" or nil, rim = d <= top and C.up or nil, on = d == s.sel, fn = function() s.sel = d end}
    end
    local at = s.sel
    local rows = {{"Monsters", "level " .. math.min(DEEP.base_level + at, DEEP.max_enemy_level)}, {"Sand", UI.time(DEEP.clock_ticks / 60)}}
    if at >= DEEP.elite_from_depth then table.insert(rows, {"Elites in every pack", "yes"}) end
    if at % DEEP.fighter_every == 0 then table.insert(rows, {"A Fighter waits", "yes"}) end
    table.insert(rows, {"Curses", at >= DEEP.second_curse_from_depth and "two" or at >= DEEP.curse_from_depth and "one" or "none"})
    return {tabs = GATE, tiles = tiles, heading = "Deeper every time. Your best: Depth " .. best, info = "The sand runs. A floor cleared late still pays, but opens nothing new.",
        card = {icon = "i_m_hourglass", name = "Depth " .. at, sub = "The Deep", text = open and "The dungeons go on below the last boss, floor after floor, for fighters of level " .. DEEP.open_level .. "." or "Opens at level " .. DEEP.open_level .. ", with floor " .. DEEP.open_floor .. " of the Dragon's Roost cleared.", rows = rows,
            buttons = {{text = "Go down", main = true, off = at > top and (open and "Clear Depth " .. at - 1 .. " first." or "The Deep is not open to you yet.") or nil, fn = function() out(p, "dungeon", {deep = at}) end}, d.weekly.open and {text = "This week's Depth", fn = function() out(p, "dungeon", {weekly = true}) end} or nil}}, fill = gate_tabs(p)}
end})

-- ---- the Open World
local LANDS = {"scrapmoor", "barrowfields", "warcamp", "deepmoss", "ember_marches", "cinderspine"}
local SHORT = {snaggle = "Boss Snaggletooth", fenwick = "Old Fenwick", gutrot = "Mother Gutrot", mazka = "Mazka"}
local function fell(c, id)
    return c ~= nil and (c.flags["world_boss_" .. id] or 0) ~= 0
end
-- The six lands as this fighter knows them: {id, name, from, to, open, bosses = {{id, unit, name, beaten}}, god = {id, unit, name, beaten}}.
function UI.lands(p)
    local c, list = me(p), {}
    for i, id in LANDS do
        local r = DB.get("world/regions/" .. id)
        local levels = r.levels or {x = 1, y = 5}
        local prefix = r.unit_prefix or "goblin_"
        local land = {id = id, i = i, name = r.name or "The Scrapmoor", from = levels.x, to = levels.y, open = c ~= nil and c.level >= levels.x, bosses = {}}
        for _, b in r.boss_camps and next(r.boss_camps) and r.boss_camps or {"snaggle", "fenwick", "gutrot", "mazka"} do
            table.insert(land.bosses, {id = b, unit = prefix .. b, name = UI.words(r.boss_names and r.boss_names[b] or SHORT[b] or b), beaten = fell(c, b)})
        end
        local arena = DB.ref(r.arena)
        local god = arena and DB.ref(arena.god)
        if god then
            local gid = god.id or "skrabba"
            land.god = {id = gid, unit = god.unit or "goblin_skrabba", name = god.display_name or "Skrabba, the Hoard Queen", beaten = fell(c, gid)}
        end
        list[i] = land
    end
    return list
end
function UI.rewind(p, land, ids)
    local L = opt("lands")
    for _, id in ids do if L then L.rewind(p, land, id) end end
end
UI.menu("lands", {screen = "cards", title = "The Open World", view = function(p, s)
    local cards = {}
    for i, l in UI.lands(p) do
        local minis, left = {}, 0
        for _, b in l.bosses do if not b.beaten then left += 1 end table.insert(minis, {icon = UI.boss_icon(b.unit), tip = b.name .. (b.beaten and "\nFallen" or "\nStanding"), lit = b.beaten, dim = not l.open}) end
        if l.god then table.insert(minis, {icon = UI.boss_icon(l.god.unit), tip = l.god.name .. (l.god.beaten and "\nFallen" or left == 0 and "\nIts gate is open" or "\nSealed"), lit = l.god.beaten, dim = not l.open or left > 0}) end
        cards[i] = {icon = "i_m_land_" .. l.id, title = l.name, sub = "Levels " .. l.from .. " to " .. l.to, minis = minis, rim = l.open and (l.god and l.god.beaten and C.gold or C.up) or nil,
            text = not l.open and "Opens at level " .. l.from .. "." or left > 0 and left .. " of its " .. #l.bosses .. " masters stand. Light all braziers to open its god's gate." or l.god and (l.god.beaten and l.god.name .. " is broken." or "The way to " .. l.god.name .. " is open.") or "",
            off = not l.open and "Opens at level " .. l.from .. "." or nil, fn = function() out(p, "lands", {land = l.id, i = i}) end}
    end
    return {tabs = {"Go out", "Timeline"}, cards = cards, heading = "Six lands past the south gate. No clock runs there. " .. party_line(p), fill = function(_, on) on.tab2 = function() UI.swap(p, "timeline") end end}
end})

-- ---- the map of the land one is in: a screen for each land (sources/kingdom-fighters/ui/land_maps.py), fog of 14 x 14 pieces, 40 x 40 lines
local FOG, LINES = 14, 40
local ICON = {gate = "i_m_back", shop = "i_c_market", board = "i_m_info", spring = "i_l_potion_health", mast = "i_c_watchtower"}
local ID = {dungeon = "mouth"}
local WHERE = {[0] = "east", "south east", "south", "south west", "west", "north west", "north", "north east"}
local function land_map(p)
    local Lands = opt("lands")
    local m = Lands and Lands.map(p)
    if not m or m.arena then return {title = "The map", empty = "You are not out in a land."} end
    local size = m.w * m.cell
    return {title = m.name, hint = "The lines cross where you stand. Point at a mark for its name. M: close", fill = function(v)
        for j = 0, FOG - 1 do
            for i = 0, FOG - 1 do
                local open = false
                for _, a in {.25, .75} do for _, b in {.25, .75} do open = open or m.seen(m.x + (i + a) * size / FOG, m.z + (j + b) * size / FOG) end end
                if not open then v["f" .. j * FOG + i + 1] = true end
            end
        end
        v["x" .. math.clamp(math.ceil((m.me.x - m.x) / size * LINES), 1, LINES)] = true
        v["y" .. math.clamp(math.ceil((m.me.z - m.z) / size * LINES), 1, LINES)] = true
        local names, states, friends = {}, {}, {}
        for i = 1, 9 do names[i], states[i] = i .. "  not found yet", " " end
        for i = 1, 4 do v["m_n" .. i], v["m_s" .. i], v["m_c" .. i] = UI.words(m.bosses[i]), "not found yet", C.muted end
        for _, k in m.marks do
            local id, icon, bg, tip = ID[k.kind] or k.kind, ICON[k.kind], "#241E2AF0", k.label
            if k.kind == "camp" then
                id, bg, icon = "c" .. k.n, k.ready and "#7A5A22" or k.done and "#3A4A35" or k.hard and "#8E1F26" or "#A8452A", nil
                states[k.n] = k.ready and "chest is ready" or k.done and "cleared" or k.hard and "hard" or k.fighter and "a Fighter leads it" or "stands"
                names[k.n], tip = k.n .. "  " .. k.label, k.label .. "\n" .. states[k.n]
            elseif k.kind == "boss" then
                id, icon, bg, tip = "b" .. k.n, UI.boss_icon(k.unit), k.done and "#3A4A35" or "#7A2A20", k.label .. (k.done and "\nFallen" or "\nField boss")
                v["m_b" .. k.n], v["m_n" .. k.n], v["m_s" .. k.n], v["m_c" .. k.n] = icon, UI.words(k.label), k.done and "fallen, brazier lit" or "stands", k.done and C.up or C.down
            elseif k.kind == "god" then icon, bg, tip = UI.boss_icon(k.unit), k.open and "#7A5A22" or bg, k.label .. (k.open and "\nOpen" or "\nFour lit braziers open it")
            elseif k.kind == "dungeon" then icon = "i_m_dungeon_" .. m.theme
            elseif k.kind == "friend" then
                id = nil
                local dx, dz = k.x - m.me.x, k.z - m.me.z
                table.insert(friends, string.format("%s: %d m %s", k.label or "Friend", math.floor(math.sqrt(dx * dx + dz * dz)), WHERE[math.floor(math.atan2(dz, dx) / (math.pi / 4) + 0.5) % 8]))
            end
            if id then v[id], v[id .. "b"] = {icon = icon or "", tip = tip}, bg end
        end
        v.m_sub, v.m_ct = "Levels " .. m.levels[1] .. " to " .. m.levels[2] .. ".  Braziers lit: " .. m.lit .. " of 4", "Camps"
        v.m_ck, v.m_cs = UI.cut(table.concat(names, "\n"), 298), table.concat(states, "\n")
        local b, jobs = Lands.bounties(p), {}
        for _, j in b and b.jobs or {} do table.insert(jobs, UI.cut(j.text, 48) .. (j.claimed and ": paid" or j.ready and ": claim it at the board" or "")) end
        v.m_jt, v.m_j = b and b.title, table.concat(jobs, "\n")
        if friends[1] then v.m_f = UI.cut(table.concat(friends, "\n"), 200) end
    end}
end
for _, l in {"scrapmoor", "barrowfields", "warcamp", "deepmoss", "ember_marches", "cinderspine"} do UI.menu("map_" .. l, {screen = "map_" .. l, title = "The map", live = 1, view = land_map}) end

-- ---- the Survive door
UI.menu("survive", {screen = "cards", title = "The Survive door", view = function(p)
    local cfg, c, cards = DB.get("survivors/survivor_config"), me(p), {}
    local best = c and (c.flags.survivors_best_seconds or 0) or 0
    local minutes = cfg.run_ticks / 3600
    for i, id in cfg.acts do
        local t, name = theme(id)
        local minis = {}
        for _, b in t.bosses do table.insert(minis, {icon = UI.boss_icon(b), tip = UI.words(string.gsub(b, "^%a+_", ""))}) end
        cards[i] = {icon = "i_m_dungeon_" .. id, title = "Act " .. i .. ": " .. name, sub = i == 1 and "From the start" or string.format("From minute %d", math.floor((i - 1) * minutes / #cfg.acts)), minis = minis, text = "The horde comes from all sides; the act ends with a boss.", rim = best >= i * minutes * 60 / #cfg.acts and C.gold or nil, fn = function() out(p, "survivor", {}) end}
    end
    return {cards = cards, heading = string.format("%d minutes, six acts. Your Skills fire by themselves, you walk and pick cards. Click to begin.%s", minutes, best > 0 and string.format(" Your best: %d:%02d.", best // 60, best % 60) or "")}
end})
end
