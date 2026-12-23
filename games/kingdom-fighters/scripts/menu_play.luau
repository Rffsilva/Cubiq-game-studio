-- world: none
-- The front door, the maker of fighters, the Esc menu, party, settings, the end of a run, the Survivor's cards, questions between players.
return function(UI)
local C = UI.C
local Go = require("go")
local Party = require("party")
local opt = UI.opt
-- The colours of the original's figures (art/human/rig.tres).
local TONES = {
    hair_color = {"#36323A", "#4A3426", "#6B4A32", "#8A5A3A", "#8E3B26", "#B5582C", "#D0A75A", "#C9B993", "#8E8A8C", "#E6E2DA"},
    eye_color = {"#1C1618", "#4A2E1E", "#6E5530", "#A8742A", "#3F7A3C", "#7D8288", "#3A64A8", "#8EC3E0", "#7B4FA8", "#B02A2A"},
    clothes_color = {"#CBBD9C", "#E8E4DA", "#8F8C88", "#3A3638", "#9C3030", "#3B5A8C", "#4E6E3A", "#6E4A2E", "#5E3C78", "#C49A3A"},
    marking_color = {"#3F6FAE", "#B83A2E", "#26222A", "#E8E4DA", "#3F8A4A", "#D6A83A", "#7A46A8", "#B8742E", "#2E8A8A", "#8A1E2E"},
    jewelry_color = {"#D9B13F", "#C9CED6", "#B8693F", "#D9948A", "#8C6A3C", "#3A3A42", "#8E9099", "#E6E8EE", "#4FA37A", "#E8DCC0"},
    armor_dye = {"#8A8490", "#9C1E28", "#2A4F9E", "#2F6B34", "#2A2628", "#E6DFCC", "#6A3A9C", "#D4A53A", "#237A7A", "#A5512A", "#C4607E"},
    skin = {"#EAD2BF", "#E0BC9F", "#D9A77C", "#C79066", "#B27A52", "#9B6643", "#835436", "#6B432B", "#543321", "#3D2418"},
}
local function sheet() return opt("sheet") end
local function rules() return opt("sheet_rules") end
function UI.short(n)
    n = math.floor(n or 0)
    return n >= 1000000 and string.format("%.1fM", n / 1000000) or n >= 100000 and n // 1000 .. "K" or UI.num(n)
end
function UI.purse(p) local S = sheet() local a = S and S.account and S.account(p) return a and a.wallet and a.wallet.gold or 0 end
function UI.xp_need(level) local R = rules() return R and R.xp_to_next and R.xp_to_next(level) or 0 end
-- "cards/axis_area" the original's way of naming a picture -> its prefab
local PART = {menu = "m", castle = "c", bosses = "b", nodes = "n", loot = "l", cards = "k", weapons = "w", armor = "a", moves = "v", slots = "o", archetypes = "h", status = "t", stat = "s", items = "l"}
function UI.art(path)
    local folder, name = string.match(path or "", "([%a_]+)/([%w_]+)$")
    if not folder then return path end
    if folder == "marks" then return "i_s_" .. name end
    if folder == "skills" then return "i_s_" .. name .. "_arcane" end
    return "i_" .. (PART[folder] or "m") .. "_" .. name
end
local CLASS_ICON = {barbarian = "i_w_war_hammer", wizard = "i_w_staff", ranger = "i_w_hunter_longbow", cleric = "i_w_sacred_mace", gladiator = "i_w_bloodsand_axe", crusader = "i_w_censer_flail", druid = "i_w_world_tree_spear", assassin = "i_h_assassin", scholar = "i_w_litany_scroll", monk = "i_w_dawnfist_wraps"}
function UI.class_icon(id)
    if id == "assassin" then return CLASS_ICON.assassin end
    local a = require("db").by_id("archetypes", id)
    return a and a.weapons and UI.gear_icon(require("db").ref(a.weapons[1])) or CLASS_ICON[id] or "i_m_rank_fighter"
end
local BAD_STATUS = {burning = 1, chilled = 1, slowed = 1, rooted = 1, poisoned = 1, bleeding = 1, stunned = 1, staggered = 1, challenged = 1, judged = 1, judgment_mark = 1, interrupted = 1, sentenced = 1, sentenced_gagged = 1, knockback = 1, ripping = 1, annotated = 1}
local PICTURED = {}
for _, id in {"annotated", "ascended", "asn_easy_prey", "asn_eclipse", "asn_killing_frost", "banner_blessing", "bleeding", "burning", "carried_ward", "challenged", "chilled", "fire_shield", "flaming_sword", "guardian_angel", "interrupted",
    "judged", "judgment_mark", "knockback", "marginalia", "monk_dojo", "monk_vault_blessing", "poisoned", "ripping", "rooted", "sanctuary_ward", "sentenced", "sentenced_gagged", "slowed", "staggered", "stunned", "uplifted", "wield_dawn"} do PICTURED[id] = true end
function UI.is_status(id) return BAD_STATUS[id] ~= nil end
function UI.buff_icon(id)
    if PICTURED[id] then return "i_t_" .. id end
    local skill = require("menu_icons").skill[id]
    return skill and UI.skill_icon(id) or "i_k_mark_up"
end
function UI.header(p, v)
    local S = sheet()
    local c = S and S.char and S.char(p)
    if not c then return end
    v.h_name, v.h_gold = UI.cut(c.name, 24) .. " · Level " .. c.level, UI.num(UI.purse(p))
    local need = UI.xp_need(c.level)
    v.h_xp = need > 0 and math.clamp(c.xp / need, 0, 1) or 1
end

-- ---- Esc
local KEYS = {{"W A S D", "Walk"}, {"Left mouse, J", "Combo"}, {"Right mouse, K", "Unique, held: Block"}, {"Q  E  F", "Specials"}, {"R, I", "Super"}, {"Space", "Dodge"}, {"X, P, Enter", "Talk, open, use"}, {"C, Tab", "Character"}, {"M", "Map"}, {"T", "Orders in a battle"}, {"Esc", "This menu, or one page back"}}
UI.menu("menu", {screen = "menu", view = function(p)
    return {title = "Kingdom Fighters", hint = "The world goes on while you read.", fill = function(v, on)
        local k, w = {}, {}
        for _, l in KEYS do table.insert(k, l[1]) table.insert(w, l[2]) end
        v.keys_k, v.keys_v = table.concat(k, "\n"), table.concat(w, "\n")
        local place = Go.place(p)
        local home = place == nil or place == "castle"
        v.m_back, v.m_home = not home or nil, home or nil
        on.resume = function() UI.close(p) end
        on.m_back = function()
            UI.ask(p, "Back to the castle", "Leave this place? What you earned so far is yours.", {"Leave", "Stay"}, function(i) if i == 1 then UI.close(p) Go.home(p, "menu") end end)
        end
        for _, name in {"character", "party", "settings", "glossary", "title"} do on["m_" .. name] = function() UI.open(p, name) end end
        on.m_quests = function() UI.open(p, "quests") end
        on.m_quit = function() UI.close(p) Go.gone(p) require("store").flush(p) game.quit(p) end
    end}
end})

-- ---- the front door
local function fighters(p) local S = sheet() return S and S.account and S.account(p).characters or {} end
local function begin(p)
    UI.close(p)
    UI.view(p)
    if Go.place(p) == nil then Go.home(p, "start") end
end
UI.begin = begin
UI.menu("title", {screen = "title", close = function(p) UI.view(p) end, view = function(p, s)
    local S, list = sheet(), {}
    -- The castle over the roofs, as long as nobody stands somewhere else.
    if Go.place(p) == nil or Go.place(p) == "castle" then
        if Go.place(p) == nil then game.hide(p) end
        require("camera").free(p)
        game.set_camera({view = "third", at = {x = -9, y = 11, z = 21}, look_at = {x = 2, y = 3, z = -24}}, p)
    end
    for i, c in fighters(p) do if c then table.insert(list, {i = i, c = c}) end end
    local active = S and S.char and S.char(p)
    return {title = "", fill = function(v, on)
        local m = {}
        local function add(text, fn, main) table.insert(m, {text = text, fn = fn, main = main}) end
        if active then add("Play: " .. UI.cut(active.name, 16) .. ", level " .. active.level, function() begin(p) end, true) end
        if #list == 0 then add("New fighter", function() UI.open(p, "creator") end, true) else add("Fighters", function() UI.open(p, "fighters") end) end
        add("Glossary", function() UI.open(p, "glossary") end)
        add("Settings", function() UI.open(p, "settings") end)
        add("Quit", function() require("store").flush(p) game.quit(p) end)
        for i, b in m do v["m" .. i], v["m" .. i .. "b"], v["m" .. i .. "f"], on["m" .. i] = b.text, b.main and C.main or "#29232EF0", b.main and "#FFF4D0" or C.bone, b.fn end
    end}
end})
UI.menu("fighters", {screen = "rows", title = "Fighters", view = function(p, s)
    local S, rows = sheet(), {}
    local a = S and S.account(p)
    for i = 1, a and #a.characters or 0 do
        local c = a.characters[i]
        if c then
            table.insert(rows, {icon = UI.class_icon(c.class), title = c.name, sub = S.class_name(c.class) .. " · Level " .. c.level, on = i == a.active, note = i == a.active and "playing" or nil,
                buttons = {{text = "Play", fn = function() if UI.did(p, S.play(p, i)) then begin(p) end end}, {text = "Delete", fn = function()
                    UI.ask(p, "Delete " .. c.name .. "?", "The fighter is gone for good. The gear goes to the family's Armory.", {{"Delete"}, {"Keep", main = true}}, function(n) if n == 1 then UI.did(p, S.delete(p, i), c.name .. " is gone.") end end)
                end}}})
        else table.insert(rows, {icon = "i_m_join_party", title = "Empty slot", sub = "A new fighter starts at level 1.", dim = true, buttons = {{text = "New", fn = function() UI.open(p, "creator", {slot = i}) end}}}) end
    end
    return {rows = rows, heading = "Five fighters to a family. They share the Armory, the gold and the jewels.", empty = "No fighters yet."}
end})

-- ---- the maker of fighters
local STEPS, RESTYLE = {"Class", "Weapon", "Face", "Hair", "Outfit", "Name"}, {"Face", "Hair", "Outfit"}
local ROWS = {Face = {{"Sex", "sex"}, {"Face", "face"}, {"Skin", "skin"}, {"Eyes", "eye_color"}}, Hair = {{"Hair", "hair"}, {"Hair color", "hair_color"}, {"Facial hair", "facial_hair"}, {"Jewelry color", "jewelry_color"}},
    Outfit = {{"Armor dye", "armor_dye"}, {"Clothes", "clothes_color"}, {"Markings", "markings"}, {"Marking color", "marking_color"}}}
local NAMES = {"Ashgrove", "Thornwall", "Emberlyn", "Greywater", "Hollis", "Marrow", "Oakheart", "Ravenna", "Stormont", "Wulfric", "Briar", "Cinder", "Dunmere", "Eskil", "Fenwyn", "Isolde", "Kestrel", "Lorcan", "Maelis", "Rowan"}
-- The fighter as it is now stands in the world beside the window: a new one as a doll before the keep, one that is restyled where they are.
local dolls, DOLL = {}, {x = 0, z = -7.5}
local function doll_away(p) if dolls[p] and game.entity(dolls[p]) then game.remove(dolls[p]) end dolls[p] = nil end
local function turned(p, s)
    local deg = 90 - s.turn
    if s.edit then
        local f = opt("player") and opt("player").fighter(p)
        if f then f.yaw = math.rad(deg) end
    elseif dolls[p] then game.move(dolls[p], s.stand, deg) end
end
local function show_hero(p, s)
    local Look = opt("look")
    if not (Look and Look.hero) then return end
    local S = sheet()
    local ok, char = true, s.edit and S.char(p)
    if not s.edit then ok, char = pcall(S.new_char, s.class, s.name, s.looks, s.weapon) end
    if ok and char then
        if s.edit then char = setmetatable({looks = s.looks}, {__index = char}) end
        -- One chooses a face and hair without the helm on.
        if s.bare then
            local gear = {}
            for k, v in char.gear do if k ~= "helm" then gear[k] = v end end
            char = setmetatable({looks = s.looks, gear = gear}, {__index = char})
        end
        local who = s.edit and opt("player") and opt("player").body(p) or dolls[p]
        if not who then return end
        local fine, err = pcall(Look.hero, who, char)
        if not fine then game.log("creator: " .. tostring(err)) end
    end
end
-- The usual view from above; the maker comes near and low.
UI.far = {}
function UI.view(p)
    local Cam = require("camera")
    Cam.back(p)
    Cam.far(p, UI.far[p] or 13)
end
local function near(p, s)
    local e = game.entity(p)
    if not e then return end
    require("camera").free(p)
    s.stand = s.stand or (s.edit and e.pos or {x = DOLL.x + (p % 5) * 1.6, y = 0.05, z = DOLL.z})
    -- The camera stands south and looks a little past the fighter so that it is right of the window.
    local far, high, side = s.bare and 2.1 or 4.6, s.bare and 1.75 or 1.45, s.bare and 0.78 or 1.75
    game.set_camera({view = "third", at = {x = s.stand.x - side, y = s.stand.y + high, z = s.stand.z + far}, pitch = s.bare and -4 or -7, yaw = -90}, p)
end
local function choices(s, key)
    local L = sheet().LOOKS
    local list = L[key]
    if type(list) == "table" and type(list[1]) == "table" then list = list[(s.looks.sex or 0) + 1] end
    return list or {}
end
UI.menu("creator", {screen = "creator", open = function(p, args, s)
    local S = sheet()
    if not S then return end
    s.edit, s.slot = args and args.edit or false, args and args.slot
    s.page_data = S.page_creator(p)
    s.looks = s.edit and table.clone(S.char(p).looks or {}) or table.clone(s.page_data.default or {})
    s.class, s.name, s.turn = "cleric", NAMES[game.random(#NAMES)], 0
    if s.edit then s.name = S.char(p).name end
    near(p, s)
    if not s.edit then
        doll_away(p)
        dolls[p] = game.spawn{kind = "hero", name = "", pos = s.stand, yaw = 90, rig = "human"}
    end
    turned(p, s)
    show_hero(p, s)
end, close = function(p, s)
    doll_away(p)
    UI.view(p)
    if s.edit and opt("player") then opt("player").refresh(p) end
end, view = function(p, s)
    local S = sheet()
    if not (S and s.page_data) then return {title = "New fighter", fill = function(v) v.can_close = true end} end
    local steps = s.edit and RESTYLE or STEPS
    local tab = s.tab or 1
    local step, last = steps[tab], tab == #steps
    local bare = step == "Face" or step == "Hair"
    if bare ~= (s.bare or false) then s.bare = bare near(p, s) show_hero(p, s) end
    local cls
    for _, c in s.page_data.classes do if c.id == s.class then cls = c end end
    return {title = s.edit and "Appearance: " .. s.name or "New fighter", tabs = steps, fill = function(v, on)
        local has_any = S.char(p) ~= nil
        v.can_close, v.has_back, v.go = has_any or nil, tab > 1 or nil, last and (s.edit and "Save" or "Begin") or "Next"
        on.back = function() s.tab = tab - 1 end
        on.go = function()
            if not last then s.tab = tab + 1 return end
            if s.edit then UI.did(p, S.restyle(p, s.looks)) UI.back(p) return end
            local made, why = S.create(p, {name = s.name, class = s.class, looks = s.looks, weapon = s.weapon, slot = s.slot})
            if not made then UI.say(p, why or "That can't be done now.", true) return end
            UI.cue(p, "ui_confirm")
            begin(p)
        end
        on.turn_l = function() s.turn = (s.turn - 45) % 360 turned(p, s) end
        on.turn_r = function() s.turn = (s.turn + 45) % 360 turned(p, s) end
        if step == "Class" then
            for i, c in s.page_data.classes do
                UI.tile(v, on, "t" .. i, {icon = UI.class_icon(c.id), rim = c.ring and c.ring[1], on = c.id == s.class, tip = c.name .. "\n" .. (c.stats or ""), fn = function() s.class, s.weapon = c.id, nil show_hero(p, s) end})
                v["t" .. i .. "n"], v["t" .. i .. "c"] = c.name, c.id == s.class and C.pale or C.bone
            end
        elseif step == "Weapon" then
            for i, w in cls and cls.weapons or {} do
                if i > 10 then break end
                local cur = w.id == (s.weapon or cls.weapon_id)
                UI.tile(v, on, "t" .. i, {icon = UI.gear_icon(w.id), on = cur, tip = w.name .. "\n" .. (w.note or ""), fn = function() s.weapon = w.id show_hero(p, s) end})
                v["t" .. i .. "n"], v["t" .. i .. "c"] = UI.cut(w.name, 19), cur and C.pale or C.bone
                if cur then v.d_name, v.d_text, v.d_sub = w.name, w.note, "Nothing is locked in: stats and weapons decide what you become." end
            end
        elseif step == "Name" then
            v.n_on, v.n_name, v.n_help = true, s.name ~= "" and s.name or "...", "Up to 24 letters. You can also type the name as a chat line."
            local function add(t) if #s.name < 24 then s.name ..= t end end
            for b = string.byte("A"), string.byte("Z") do
                local ch = string.char(b)
                on["key_" .. ch] = function() add((s.name == "" or string.sub(s.name, -1) == " ") and ch or string.lower(ch)) end
            end
            on.key_back = function() s.name = UI.head(s.name, #s.name - 1) end
            on.key_space = function() if s.name ~= "" then add(" ") end end
            on.key_clear = function() s.name = "" end
            on.key_dice = function() s.name = NAMES[game.random(#NAMES)] end
        else
            for q, row in ROWS[step] do
                local title, key = row[1], row[2]
                if key == "facial_hair" and s.looks.sex == 1 then title, key = "Jewelry", "jewelry" end
                if not (key == "jewelry_color" and (s.looks.sex ~= 1 or (s.looks.jewelry or 0) == 0)) and not (key == "marking_color" and (s.looks.markings or 0) < 3) then
                    local list, colors, now = choices(s, key), TONES[key], s.looks[key] or 0
                    local name = key == "skin" and "" or list[now + 1] or ""
                    v["o" .. q] = title .. (name ~= "" and ": " .. name or "")
                    for i = 1, math.min(12, #list) do
                        local k = "o" .. q .. "_" .. i
                        v[k .. "on"], v[k .. "e"] = true, now == i - 1 and C.gold or "#00000000"
                        v[k], v[k .. "f"], v[k .. "b"] = colors and "" or list[i], now == i - 1 and C.pale or C.bone, colors and colors[i] or now == i - 1 and "#5E4519" or C.stone
                        on[k] = function()
                            s.looks[key] = i - 1
                            if key == "sex" then s.looks.face, s.looks.hair, s.looks.facial_hair, s.looks.jewelry = 0, 0, 0, 0 end
                            show_hero(p, s)
                        end
                    end
                end
            end
        end
        if step == "Class" and cls then
            v.d_name, v.d_text, v.d_sub = cls.name, cls.text, "Level 1 · " .. (cls.weapon or "") .. " · " .. (cls.stats or "")
            for i, k in cls.skills or {} do if i <= 4 then v["d" .. i], v["d" .. i .. "n"] = {icon = UI.skill_icon(k.id), tip = k.name}, k.name end end
        end
    end}
end})
function UI.chat(p, text)
    local set = UI.name(p) == "settings" and UI.state(p)
    if set and set.naming then
        local S = sheet()
        set.naming = nil
        UI.did(p, S.set_family(p, string.sub(tostring(text), 1, 24)), "The family of " .. S.account(p).family .. ".")
        UI.redraw(p)
        return
    end
    local s = UI.name(p) == "creator" and UI.state(p)
    if not s or s.edit then return end
    s.name = UI.head(string.gsub(tostring(text), "[%c<>{}|]", ""), 24)
    UI.redraw(p)
end
function UI.welcome(p)
    game.after(0.2, function()
        if not game.entity(p) then return end
        local S = sheet()
        if not (S and S.char) or Go.place(p) then return end
        UI.open(p, "title")
    end)
end

-- ---- party
local WHERE = {castle = "In the courtyard", dungeon = "Down in a dungeon", lands = "Out in the open lands", survivor = "Fighting the horde", battle = "In a battle", duel = "In the Duel Pit", training = "In the Training Room", tutorial = "At a lesson"}
local function called(p) local S, e = sheet(), game.entity(p) local c = S and S.char and S.char(p) return c and c.name or e and e.name or "A fighter" end
local function answer(p, yes)
    if not yes then Party.decline(p) return end
    if Party.accept(p) then UI.say(p, "You are in the party.") else UI.say(p, "The party is full, or has gone.", true) end
end
UI.menu("party", {screen = "rows", title = "Party", live = 1, view = function(p)
    local S, g, rows = sheet(), Party.of(p), {}
    local function face(m) local c = S and S.char and S.char(m) return c and UI.class_icon(c.class) or "i_m_rank_fighter", c end
    local from = Party.invited(p)
    if from then
        table.insert(rows, {icon = "i_m_join_party", title = called(from) .. " asks you to join", sub = "You go out together: dungeons, lands and battles.", on = true,
            buttons = {{text = "Join", fn = function() answer(p, true) end}, {text = "Not now", fn = function() answer(p, false) end}}})
    end
    for _, m in g.members do
        local icon, c = face(m)
        local e, b, place = game.entity(m), {}, Go.place(m)
        if m == p then if g.size > 1 then b[1] = {text = "Leave", fn = function() Party.leave(p) UI.say(p, "You left the party.") end} end
        else
            if place ~= Go.place(p) and Go.can_follow(m) then b[1] = {text = "Go there", fn = function() local why = Go.follow(p, m) if why ~= "" then UI.say(p, why, true) else UI.close(p) end end} end
            if g.leader == p then table.insert(b, {text = "Dismiss", fn = function() Party.kick(p, m) end}) end
        end
        table.insert(rows, {icon = icon, title = c and c.name or e and e.name or "?", sub = (c and S.class_name(c.class) .. " · Level " .. c.level or "") .. (e and e.name ~= "" and " · " .. e.name or "") .. (m ~= p and " · " .. (WHERE[place] or "At the door") or ""),
            note = #b < 2 and m == g.leader and "leader" or nil, on = m == p, buttons = b})
    end
    for _, m in game.players() do
        if not table.find(g.members, m) then
            local icon, c = face(m)
            table.insert(rows, {icon = icon, title = called(m), sub = (WHERE[Go.place(m)] or "At the door") .. (c and " · Level " .. c.level or ""), dim = true, buttons = c and g.size < Party.MAX and {{text = "Invite", fn = function()
                Party.invite(p, m)
                UI.say(p, "The invitation is on its way.")
                if Go.place(m) == "castle" and not UI.is_open(m) then
                    UI.ask(m, "A party", called(p) .. " asks you to join a party. You go out together: dungeons, lands and battles.", {"Join", "Not now"}, function(i) answer(m, i == 1) end)
                else UI.toast(m, called(p) .. " asks you to join a party. Esc, Party.", "gold") end
            end}} or nil})
        end
    end
    return {rows = rows, heading = string.format("%d of %d fighters. The leader opens the doors; everybody who is home goes along.", g.size, Party.MAX)}
end})

-- ---- settings: automatic attacks and the eye above
local AUTO = {{"Combo", 1, "i_k_axis_damage"}, {"Unique", 2, "i_k_axis_poise"}, {"Specials", 4, "i_s_fireball_fire"}, {"Supers", 8, "i_k_mark_evolve"}}
local PRESETS = {{"Manual", 0}, {"Survivor", 7}, {"Fully", 15}}
UI.menu("settings", {screen = "rows", title = "Settings", view = function(p, s)
    local S, rows = sheet(), {}
    local a = S and S.account(p)
    local mask, name = a and a.auto or 0, "Custom"
    for _, x in PRESETS do if x[2] == mask then name = x[1] end end
    local function set(m) a.auto = m S.touch(p, "acc") S.changed(p) end
    if a then
        table.insert(rows, {head = true, icon = "i_m_auto_" .. (name == "Manual" and "manual" or name == "Survivor" and "survivor" or "fully"), title = "Combat options (automatic attacks)", sub = "Preset: " .. name, note = nil,
            buttons = {{text = mask == 0 and "Survivor" or "Manual", fn = function() set(mask == 0 and 7 or 0) end}, {text = mask == 15 and "Manual" or "Fully", fn = function() set(mask == 15 and 0 or 15) end}}})
        for _, x in AUTO do
            local on = mask // x[2] % 2 == 1
            table.insert(rows, {icon = x[3], title = x[1], sub = on and "Fires by itself" or "You press it", note = on and "on" or "off", on = on, fn = function() set(on and mask - x[2] or mask + x[2]) end})
        end
    end
    local far = UI.far[p] or 13
    table.insert(rows, {icon = "i_m_stop_gatekeeper", title = "Eye above the fight", sub = "How far away you look from", note = far .. " m", buttons = {{text = "Nearer", fn = function() UI.far[p] = math.max(9, far - 1) UI.view(p) end}, {text = "Farther", fn = function() UI.far[p] = math.min(18, far + 1) UI.view(p) end}}})
    table.insert(rows, {icon = "i_m_settings", title = "Sound, screen and keys", sub = "Volume and fullscreen belong to the Cubiq window you play in.", dim = true})
    if a then table.insert(rows, {icon = "i_m_kingdom", title = "Family", sub = a.family ~= "" and a.family or "Your family has no name yet", buttons = {{text = "Color", fn = function()
        local i = (table.find(S.COLORS, a.color) or 0) % #S.COLORS + 1
        UI.did(p, S.set_family(p, a.family, S.COLORS[i]), "A new sash.")
    end}, {text = "Name", fn = function() s.naming = true UI.say(p, "Type your family's name as a chat line.") end}}, color = a.color}) end
    return {rows = rows}
end})

-- ---- the end of a run: {title, won, lines, loot, buttons = {{id, text}}, done}
local function loot_tile(x)
    if type(x) ~= "table" then return {icon = "i_m_stop_kingdom_bank", tip = tostring(x)} end
    local it = x.item or x.gear or (x.id and x.rarity and x) or nil
    if it then
        local b = opt("gear_items") and opt("gear_items").bake(it)
        return {icon = UI.gear_icon(b or it), rim = UI.RARITY[it.rarity or 0], label = (it.level or 0) > 0 and "+" .. it.level or nil, tip = (x.name or b and b.display_name or "") .. "\n" .. (UI.RARITY_NAME[it.rarity or 0] or "")}
    end
    if x.kind == "gold" or x.gold then local n = x.n or x.gold or x.amount return {icon = "i_l_gold_coin", rim = C.gold, label = UI.short(n), tip = UI.num(n) .. " gold"} end
    if x.kind == "jewel" or x.jewel then
        local k = x.jewel or x.id or x.type or 0
        local name = type(k) == "number" and ({[0] = "power", "chance", "chaos", "upgrade", "shuffle"})[k] or tostring(k)
        return {icon = "i_l_jewel_" .. name, rim = C.epic, count = x.n or 1, tip = "Jewel of " .. UI.words(name)}
    end
    if x.kind == "goods" then return {icon = "i_c_" .. tostring(x.id or "food"), label = UI.short(x.n), tip = UI.words(x.id)} end
    if x.kind == "skill" then return {icon = UI.skill_icon(x.id), rim = C.epic, tip = x.name or UI.words(x.id)} end
    return {icon = x.icon and UI.art(x.icon) or "i_m_stop_kingdom_bank", label = x.n and tostring(x.n) or nil, tip = x.text or x.name or ""}
end
UI.loot_tile = loot_tile
UI.menu("result", {screen = "summary", view = function(p, s, r)
    local tiles, buttons = {}, {}
    for _, x in r.loot or {} do table.insert(tiles, loot_tile(x)) end
    for i, b in r.buttons or {{id = "leave", text = "Back to the castle"}} do
        table.insert(buttons, {text = b.text, main = i == 1, off = b.off, fn = function() UI.close(p) if r.done then r.done(b.id) elseif r.fn then r.fn(b.id) else Go.home(p, "done") end end})
    end
    local lines = {}
    for _, l in r.lines or {} do table.insert(lines, l) end
    local first = table.remove(lines, 1)
    return {title = r.title or (r.won and "Victory" or "You fell"), color = r.won and C.gold or r.won == false and C.down or C.pale, sub = first, numbers = r.numbers, heading = #tiles > 0 and "What you bring home" or nil,
        tiles = tiles, info = table.concat(lines, "\n"), buttons = buttons}
end})
UI.menu("death", {screen = "ask", view = function(p, s, r)
    r = r or {}
    return {title = r.title or "You are down", text = r.text or "A friend can stand over you and help you up. Alone, the run ends here.", buttons = r.buttons or {{text = "Back to the castle", main = true, fn = function() UI.close(p) Go.home(p, "down") end}}}
end})

-- ---- cards of a Survivor run level: {title, cards = {{title, label, text, icon}}, pick = function(i)}
local RIM = {empower = "#4A7FD0", upgrade = "#A66CFF", stat = "#6FBF5A", boon = "#E8B84A", evolve = "#FF8A3D", magnet = "#8C6A2C", heal = "#B8323A"}
UI.menu("cards", {screen = "picks", view = function(p, s, a)
    local cards = {}
    for i, c in a.cards or {} do
        local icon = c.icon and string.find(c.icon, "/", 1, true) and UI.art(c.icon) or c.skill and UI.skill_icon(c.skill) or c.icon
        table.insert(cards, {icon = icon or "i_k_mark_up", title = c.title, sub = c.label or c.sub, text = c.text, rim = RIM[c.kind], fn = function() a.pick(i) end})
    end
    return {title = a.title or "Pick a card", heading = a.heading or "Click a card, or press Q, E or F.", cards = cards, buttons = a.buttons}
end})
end
