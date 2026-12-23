-- world: none
-- What all modes share: fighters made from the original's ready-made ones, a player's way in and out of a mode's place,
-- words on their screen, and pay at the end.
local U = require("units")
local DB = require("db")
local K = {last = {}}         -- last: the result page a player has open
local parts = {}
-- Another part of the game, or an empty table while it is not there: `K.part("sheet").gold`.
function K.part(name)
    local m = parts[name]
    if not m then
        local ok, got = pcall(require, name)
        m = ok and type(got) == "table" and got or {}
        if ok then parts[name] = m end
    end
    return m
end
function K.call(name, fn, ...)
    local f = K.part(name)[fn]
    if not f then return nil end
    local ok, a, b = pcall(f, ...)
    if not ok then game.log(name .. "." .. fn .. ": " .. tostring(a)) return nil end
    return a, b
end
function K.name(p) local e = game.entity(p) return e and e.name or "" end
function K.title(id) return (string.gsub(string.gsub(tostring(id), "_", " "), "^%l", string.upper)) end

-- ---- fighters
K.SLOTS = {"helm", "gloves", "chest", "pants"}
K.STATS = {"strength", "intelligence", "dexterity", "spirit", "carry_weight", "vitality"}
-- The six stats of a fighter as F.add reads them, with what follows from them: Health, Mana, Stamina.
function K.derive(spec)
    local rules = K.part("sheet_rules")
    if not rules.derived then return spec end
    local st = {level = spec.level, max_health = spec.base_health, max_mana = spec.base_mana, weapon = spec.weapon, race = spec.race_data, unit = spec.unit_data, party = spec.party or 1, deep_levels = spec.deep_levels}
    for _, k in K.STATS do st[k] = spec.stats[k] or 0 end
    for _, k in K.SLOTS do st[k] = spec.armor and spec.armor[k] end
    local d = rules.derived(st)
    spec.hp, spec.mana, spec.stamina, spec.derived = d.max_health, d.max_mana, d.max_stamina, d
    return spec
end
-- A FighterStats of the data (a preset, a tutorial student, a dummy) as a spec for F.add. o: team, place, level, share (of its stats).
function K.spec(res, o)
    local w = DB.ref(res.weapon) or DB.get("weapons/fists/fists")
    local spec = {name = res.display_name, team = "kingdom", level = res.level, rank = res.rank, stats = {}, armor = {}, weapon = w, unique = w.unique,
        specials = DB.refs(res.specials), supers = DB.refs(res.supers), dodge = DB.ref(res.dodge), speed = res.move_speed, radius = res.body_radius, dmg = 100,
        base_health = res.max_health, base_mana = res.max_mana, regen = res.health_regen, unit_data = DB.ref(res.unit), super_gauge = true}
    for k, v in o or {} do if k ~= "share" then spec[k] = v end end
    for _, k in K.STATS do spec.stats[k] = math.floor((res[k] or 0) * (o and o.share or 1)) end
    for _, k in K.SLOTS do spec.armor[k] = DB.ref(res[k]) end
    if spec.unit_data then spec.telegraphs = spec.unit_data.telegraphs end
    local set = res.weapon and (res.ender_pick > 0 or res.unique_pick > 0) and K.moves(w)
    if set then
        spec.weapon = DB.copy(w, {heavy_attack = set.enders and set.enders[res.ender_pick + 1] or w.heavy_attack, unique = set.uniques and set.uniques[res.unique_pick + 1] or w.unique})
        spec.unique = spec.weapon.unique
    end
    return K.derive(spec)
end
-- The figures of a race are read ahead of its coming, one after another, not in the tick it stands there.
local HIDES = {troll = {"_bog", "_frost", "_mountain"}, dragonkin = {"_ember", "_frost"}}
function K.figures(race, ...)
    local Look = K.part("look")
    if not Look.want then return end
    for _, unit in {"grunt", "grunt_bow", "champion", "elite"} do
        Look.want(race .. "_" .. unit)
        for _, hide in HIDES[race] or {} do Look.want(race .. "_" .. unit .. hide) end
    end
    for _, name in {...} do Look.want(string.match(name, "[^/]+$")) end
end
function K.moves(w)
    for _, path in DB.list("weapon_moves") do
        local set = DB.get(path)
        if set.uniques and set.uniques[1] == w.unique then return set end
    end
    return nil
end
-- The ten ready-made classes, in the original's order, then their second weapons.
K.PRESETS = {"barbarian_war_hammer", "wizard_wand", "ranger_kestrel_knives", "cleric_penitent_lash", "gladiator_colosseum_halberd", "crusader_dawnbreaker", "druid_elderthorn_spear",
    "assassin_gloamfrost_spellblade", "scholar_codex_of_ages", "monk_windreaper", "barbarian_greatmaul", "wizard_staff", "ranger_galewing_recurve", "cleric_last_rite_sceptre", "gladiator_bloodsand_axe",
    "crusader_censer_flail", "druid_thornroot_cudgel", "assassin_rimeblood_kris", "scholar_litany_scroll", "monk_dawnfist_wraps"}
function K.preset(i) return DB.get("presets/" .. K.PRESETS[(i - 1) % #K.PRESETS + 1]) end
function K.class_of(i) return string.match(K.PRESETS[(i - 1) % #K.PRESETS + 1], "^%a+") end
-- A fighter that is not a player: an entity, its look, its AI ("ai/versus"...). Returns f.
function K.spawn(spec, pos, yaw, o)
    o = o or {}
    local F, AI = K.part("fight"), K.part("ai")
    local id = game.spawn{kind = o.kind or "fighter", name = spec.name or "", pos = pos, yaw = math.deg(yaw or 0), props = {foe = true}}
    local f = F.add(id, spec)
    f.pos = f.pos or pos
    f.modes = {spawned = true}
    if o.ai and AI.add then AI.add(f, DB.get(o.ai), {pos = pos}) end
    if o.class then K.dress(f, o.class, o.char, spec.weapon)
    elseif o.race then K.call("look", "foe", id, o.race, o.unit or "grunt", 0, 1) K.call("look", "weapon", id, spec.weapon)
    else game.rig(id, "human") end
    return f
end
function K.remove(f)
    if not f then return end
    K.call("ai", "remove", f)
    if f.foes then K.call("foes", "remove", f) return end
    K.call("fight", "remove", f)
    if f.modes and f.modes.spawned and game.entity(f.id) then game.remove(f.id) end
end

-- ---- a player's fighter in a mode
local inside, told = {}, {}
-- Puts p's fighter into a place with this spec, whole and awake.
function K.enter(p, place, spec, pos, yaw)
    local F = K.part("fight")
    local f = F.of(p)
    spec.place = place
    if not f then
        game.move(p, pos)
        f = F.add(p, spec)
    end
    f.sheet, f.tireless, f.free_skills, f.free_supers, f.tombstone, f.dormant, f.no_harm, f.form_moves = nil, nil, nil, nil, nil, nil, nil, nil
    F.refit(f, spec)
    F.enter(f, place, {x = pos.x, y = pos.y or 0, z = pos.z})
    F.renew(f)
    f.sg, f.yaw = 0, yaw or f.yaw
    inside[p] = place
    return f
end
-- The character p plays, as a spec.
function K.mine(p) return table.clone(K.part("sheet").spec(p)) end
-- Flat ground without walls: monsters need no rays there, only the edge. {x, z} the middle, half {x, z}; more(x, z, r) -> true: also closed.
function K.field(place, c, half, more)
    K.part("fight").arena(place, {blocked = function(x, z, r) return math.abs(x - c.x) > half.x - r or math.abs(z - c.z) > half.z - r or more ~= nil and more(x, z, r) end})
end
-- A player walks by the engine: past the edge it is set back.
function K.rope(f, c, half)
    local x, z = U.clamp(f.pos.x, c.x - half.x + f.r, c.x + half.x - f.r), U.clamp(f.pos.z, c.z - half.z + f.r, c.z + half.z - f.r)
    if math.abs(x - f.pos.x) + math.abs(z - f.pos.z) > .05 then K.part("fight").warp(f, {x = x, y = f.pos.y, z = z}) end
end
-- A hero's figure and weapon on whoever stands for f.
function K.dress(f, class, char, weapon)
    K.call("look", "hero", f.body, char or {class = class, gear = {weapon = weapon}, looks = {}})
    if K.part("look").weapon then K.call("look", "weapon", f.body, weapon or f.weapon) end
end
function K.exit(p)
    K.last[p] = nil -- a result page left open answers nothing any more
    if not inside[p] then return end
    inside[p] = nil
    K.lock(p, false)
    local F = K.part("fight")
    local f = F.of(p)
    if f then
        -- Its own gear, Skills and clothes again, on its feet: the next place takes it from here.
        f.tireless, f.free_skills, f.free_supers, f.tombstone, f.dormant, f.no_harm = nil, nil, nil, nil, nil, nil
        K.call("player", "refresh", p)
        F.renew(f)
        F.enter(f, "nowhere")
    end
    for _, k in {"mode_title", "mode_clock", "mode_right", "mode_bar", "mode_bar_text", "mode_hint", "mode_order"} do K.hud(p, k, nil) end
    told[p] = nil
    K.call("hud", "boss", p, nil)
    K.call("ui", "guide", p, nil)
    game.set_lighting(nil, p)
end
-- Hands and feet still; `watching`: only the hands, something else moves the fighter.
function K.lock(p, on, watching)
    K.call("player", "lock", p, on)
    local f = K.part("fight").of(p)
    if f then f.locked = on and not watching or nil end
end
-- In a mode's place the mode decides what a fall means.
function K.falls()
    K.call("player", "on_fall", function(p) return inside[p] ~= nil end)
end
-- What a mode tells its player, put where the HUD has room: title over the map's place, four lines at the right, a hint above the fight.
-- Keys: mode_title, mode_clock, mode_right, mode_bar (0 to 1) with mode_bar_text, mode_order, mode_hint.
function K.hud(p, key, value)
    local t = told[p]
    if not t then t = {} told[p] = t end
    if t[key] == value then return end
    t[key] = value
    if key == "mode_title" then K.call("hud", "set", p, "place", value)
    elseif key == "mode_hint" then K.call("hud", "set", p, "goal", value)
    else
        local bar = t.mode_bar_text and string.format("%s  %d%%", t.mode_bar_text, math.floor((t.mode_bar or 0) * 100)) or false
        K.call("hud", "set", p, "side", {t.mode_clock or false, t.mode_right or false, bar, t.mode_order or false})
    end
end
-- Big words in the middle, gone after a while. kind: "good", "bad" or nil.
local COLOR = {good = "#E8B84A", bad = "#E0605C"}
function K.banner(p, text, kind, seconds) K.call("hud", "note", p, text, nil, COLOR[kind], seconds or 3) end
function K.say(p, text, kind) K.call("ui", "toast", p, text, kind) end
function K.clock(seconds) seconds = math.max(0, math.floor(seconds)) return string.format("%02d:%02d", seconds // 60, seconds % 60) end
function K.cue(name, at) K.call("sound", "cue", name, at) end

-- ---- pay
-- XP of a kill the original's way: rank ("grunt".."boss"), its level, the player's, how many share it, a percent on top.
function K.kill_xp(rank, level, mine, party, percent)
    return K.part("sheet_rules").kill_xp and K.part("sheet_rules").kill_xp(rank, level, mine, party, {race_fighter = rank == "fighter", percent = percent}) or 0
end
function K.chest_xp(level, depth, mine, percent) return K.part("sheet_rules").chest_xp and K.part("sheet_rules").chest_xp(level, depth, mine, percent) or 0 end
function K.level(p) local c = K.call("sheet", "char", p) return c and c.level or 1 end
-- The end of a run on the player's screen: {title, won, lines = {...}, loot = {...}, buttons = {{id, text}}}, fn(button id).
function K.result(p, r, fn)
    r.done = function(id) if K.last[p] == r then K.answer(p, id) end end
    r.fn = fn
    -- A list of drops carries its sums by name; the page wants the pieces.
    local loot = {}
    for _, x in ipairs(r.loot or {}) do table.insert(loot, x) end
    r.loot = loot
    r.at = game.time()
    K.last[p] = r
    for _, l in r.lines do game.log(K.name(p) .. ": " .. l) end
    K.call("ui", "open", p, "result", r)
end
-- What the result screen calls (and a test may): the button pressed.
function K.answer(p, id)
    local r = K.last[p]
    if not r then return end
    K.last[p] = nil
    K.call("ui", "close", p)
    if r.fn then r.fn(id) end
end
-- A result closed with Esc means its last button: leave.
function K.watch()
    for p, r in K.last do
        if not game.entity(p) then K.last[p] = nil
        elseif game.time() - r.at > .5 and not K.call("ui", "is_open", p) then K.answer(p, r.buttons[#r.buttons].id) end
    end
end
function K.near_flat(a, b, d) local x, z = a.x - b.x, a.z - b.z return x * x + z * z <= d * d end
K.dist = U.dist
return K
