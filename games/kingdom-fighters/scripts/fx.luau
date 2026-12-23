-- world: none
-- What every Skill, blow, zone, shot and warning looks like. Fight calls these (or its hooks do); nothing here
-- changes the fight. The size drawn is the size that hits. The looks are the original's (fx_looks), the pieces fx_kit's.
local DB = require("db")
local U = require("units")
local L = require("fx_looks")
local K = require("fx_kit")
local Cam = require("camera")
local Fx = {}
local F
local cos, sin, max, min, deg, floor = math.cos, math.sin, math.max, math.min, math.deg, math.floor
local PX = U.PX

-- [glow, core] for marks and lights; the materials have the same names.
local COLOR = {
    blunt = {"#c8873a", "#f2d29a"}, slash = {"#d9dde4", "#ffffff"}, pierce = {"#e8d9b8", "#ffffff"}, arcane = {"#9b5cff", "#eadcff"}, holy = {"#f2c14e", "#fff6d8"},
    fire = {"#ff6a2b", "#ffd27a"}, nature = {"#7fb83a", "#e2f5b0"}, ice = {"#7fd8e8", "#f0fdff"}, sacred = {"#e88aa8", "#fff0f5"}, lightning = {"#6fa8ff", "#f4f9ff"},
    ki = {"#3ec9a7", "#e6fff8"}, rage = {"#b8323a", "#f6a48a"}, night = {"#4c5ed8", "#dce4ff"}, saffron = {"#f09a1a", "#fff0c4"},
}
Fx.colors = COLOR
-- A steel Skill takes its user's colours (the archetypes' accents).
local ACCENT = {barbarian = "blunt", wizard = "arcane", ranger = "rage", cleric = "holy", gladiator = "blunt", crusader = "fire", druid = "nature", assassin = "night", scholar = "sacred", monk = "saffron"}
local STEEL = {blunt = true, slash = true, pierce = true}
local GLOWS = {arcane = 1, holy = 1, fire = 1.3, ice = 0.9, sacred = 1, lightning = 1.4, ki = 1, nature = 0.6, night = 0.8, saffron = 0.8}

-- The impact ladder's rung, 1 (Combo hit) to 5 (big Super), read from the action (impact_weight.gd).
local rungs = setmetatable({}, {__mode = "k"})
local function rung(a)
    if not a then return 1 end
    local r = rungs[a]
    if r then return r end
    local id = a.id or ""
    if a.is_gauge_move or (a.super_cost or 0) > 0 then r = ((a.super_cost or 0) >= 2 or (a.super_cost or 0) <= 0 and a.poise >= 4) and 5 or 4
    elseif a.is_special then r = 3
    elseif a.gatling_slot == 3 or string.find(id, "_ender_", 1, true) or string.find(id, "_unique", 1, true) or a.gatling_slot == 0 and a.poise >= 2 then r = 2
    else r = 1 end
    rungs[a] = r
    return r
end
Fx.rung = rung
-- The element that colours an action.
local els = setmetatable({}, {__mode = "k"})
local function element(a)
    if not a then return "blunt" end
    local e = els[a]
    if e then return e end
    e = L.el[a.id] or "blunt"
    if STEEL[e] and rung(a) >= 2 then e = ACCENT[L.arche[a.id] or ""] or e end
    if not L.el[a.id] then
        local s = a.hit_status and DB.ref(a.hit_status)
        e = s and L.status[s.id] or a.required_class == 2 and "arcane" or a.required_class == 3 and "holy" or e
    end
    els[a] = e
    return e
end
Fx.element = element

local function sz(f) return (f.size or 100) / 100 end               -- fight keeps a body's size in percent
local function chest(f) return sz(f) * 1.05 end
local function mid(f) return K.at(f.pos, chest(f)) end
local function area_m(f, a) return F and F.area_of(f, a) or a.area_radius * sz(f) * PX end
local function reach_m(f, a) return F and F.reach_of(f, a) or 0.6 * sz(f) + a.reach * sz(f) * PX end
local function cone(a) return F and F.cone_of(a) or max(0, a.cone_percent) / 100 end
local function half_m(f, a, reach) return max((a.half_width or 0) * sz(f) * PX, reach * cone(a)) end
local function yaw_of(f, act)
    local d = act and act.dir
    return type(d) == "table" and (d.x ~= 0 or d.z ~= 0) and U.yaw(d) or type(d) == "number" and d or f.yaw or 0
end
local function scar(el, pos, r, g)
    if g < 3 then return end
    local m = el == "ice" and "z_scar_frost" or (el == "fire" or el == "arcane" or el == "lightning" or el == "holy") and "z_scar_scorch" or "z_scar_crack"
    K.plate(m, pos, 0.012 + game.random() * 0.008, r * 0.9, ({0, 0, 3, 6, 9})[g], false, game.random() * 6.28)
end

-- ---- areas round a caster (or a burst on a spot): R is what hits, `last` how long it goes on
local function area(shape, el, pos, R, g, last, yaw)
    local long = last > 0.6
    local function form(name, o) o = o or {} o.el, o.pos, o.scale, o.yaw = o.el or el, pos, o.scale or R, o.yaw or yaw return K.form(name, o) end
    if shape == "quake" then
        form("spikes") form("wave") K.burst("dustbig", pos, 0.2, nil, 2)
    elseif shape == "spin" then form("spin", {seconds = max(0.36, last)})
    elseif shape == "gale" then form("spin", {seconds = max(0.36, last)}) form("tornado", {seconds = max(0.5, last), scale = R * 0.9})
    elseif shape == "sweep" then form("spin", {seconds = max(0.3, last), pieces = 1}) K.burst("dust", pos, 0.1, nil, 1)
    elseif shape == "nova" or shape == "sky_bolts" then
        form("nova") form("wave")
        if el == "lightning" then for i = 1, min(4, g) do K.form("zap", {el = el, pos = K.ahead(pos, i * 6.28 / min(4, g), R * 0.7), scale = 1.1}) end end
    elseif shape == "flames" then form("flames", {seconds = max(0.7, last)}) form("wave")
    elseif shape == "frost" then form("spikes", {el = "ice"}) form("wave") K.plate("z_ice", pos, 0.03, R, max(0.9, last))
    elseif shape == "thorns" or shape == "bloom" then form("spikes", {el = "nature"}) form("wave") K.burst("zone_nature", pos, 0.3, nil, 2)
    elseif shape == "holy_light" then
        K.form("rune", {el = el, model = "z_" .. el, pos = pos, scale = R, seconds = max(0.9, last)})
        local n = g >= 5 and 5 or 3
        for i = 1, n do K.form("pillar", {el = el, pos = K.ahead(pos, i * 6.28 / n, R * 0.62), scale = max(0.4, R * 0.36), yaw = i}) end
        if g >= 4 then K.form("pillar", {el = el, pos = pos, scale = R * 0.5}) end
    elseif shape == "rune_ring" then
        K.form("rune", {el = el, model = "z_" .. el, pos = pos, scale = R, seconds = max(1, last)}) form("wave")
    elseif shape == "vortex" and el ~= "arcane" and el ~= "night" then           -- a storm, not a hole
        form("tornado", {seconds = max(0.9, last), scale = R * 0.9}) form("spin", {seconds = max(0.9, last)}) form("wave")
    elseif shape == "vortex" then form("vortex", {seconds = max(0.9, last)})
    elseif shape == "meteor_shower" then
        form("rain", {model = "comet_fire", clip = long and "loop" or "go", seconds = max(1, last)}) form("wave")
    elseif shape == "sky_lightning" then for i = 1, 5 do K.form("zap", {el = el, pos = K.ahead(pos, i * 1.26, R * 0.7), scale = 1.2}) end form("wave")
    elseif shape == "clock" then form("clock", {seconds = max(1.6, last)}) form("wave")
    elseif shape == "roar" then
        for i = 1, 3 do local id = form("wave", {pieces = 14}) if i > 1 and id then K.keep(id, 0.5) end end
        K.ring(pos, 0.3, R, COLOR[el][1], 0.45, 8)
    elseif shape == "chi" then form("wave") form("ward", {seconds = max(0.6, last), scale = min(1.4, R)}) K.burst("zone_" .. el, pos, 0.4, nil, 2)
    else form("wave") form("nova") end
    K.burst("hit" .. min(5, g + 1) .. "_" .. el, pos, 0.5, nil, 2)
    scar(el, pos, R, g)
end
Fx.area = area

-- A blow in front: the reach and half width that hit, as an arc, a thrust, a slam or a bare fist.
local combo = setmetatable({}, {__mode = "k"})     -- which side the next cut comes from
local BODY = {fist = "fisthand", palm = "palmhand", knee = "fisthand"}
-- Fire, frost or dust streaming out: large tongues, and smaller ones between them.
local function breath(pos, yaw, R, el, seconds, follow)
    local size = U.clamp(3.4 / R, 0.26, 0.62)
    for i = 1, R > 8 and 3 or 2 do
        K.form("breath", {el = el, pos = pos, yaw = yaw + ({0, 0.1, -0.11})[i], y = 0.05 + 0.3 * (i - 1), scale = R * ({1, 0.8, 0.9})[i], piece = size * ({1, 0.65, 0.8})[i], seconds = seconds, follow = follow, turn = follow and true or nil, vital = true})
    end
    for i = 1, 3 do K.burst("zone_" .. el, K.ahead(pos, yaw, R * i * 0.28), 0.6, U.dir(yaw), 2) end
end
local function blow(f, act, a, el, g)
    local R = reach_m(f, a)
    local half = half_m(f, a, R)
    local yaw, pos = yaw_of(f, act), f.pos
    local shape = L.melee[a.id] or L.reach[a.id]
    local lift = (sz(f) - 1) * 0.4
    if BODY[shape] then
        K.form("punch", {model = BODY[shape], pos = K.ahead(pos, yaw, R - 0.3), yaw = yaw, scale = max(0.8, min(half, 1.4)), y = lift})
        return
    elseif shape == "crash" or shape == "stampede" then
        K.form("nova", {el = el, pos = K.ahead(pos, yaw, R * 0.55), scale = max(0.5, min(half, R * 0.6))})
        K.burst("dust", K.ahead(pos, yaw, R * 0.5), 0.2, nil, 1)
        return
    elseif shape == "sigil" or shape == "verse" then
        K.form("rune", {el = el, model = "z_" .. (el == "holy" and "holy" or "arcane"), pos = K.ahead(pos, yaw, R * 0.6), scale = max(0.5, half), seconds = 0.5})
        return
    end
    local thrust = shape == "frost_stab" or shape == "lance" or half < R * 0.34 and L.el[a.id] == "pierce" or half < R * 0.2
    if thrust then
        -- A long thrust is a thin line with its point at the end, not a point as long as it reaches.
        local point = min(R, 1.7)
        K.form("lance", {el = el, pos = K.ahead(pos, yaw, R - point), yaw = yaw, scale = point, y = lift})
        if R > point then Fx.beam(pos, K.ahead(pos, yaw, R - point * 0.5), U.clamp(half, 0.12, 0.3), el, 0.16) end
    elseif L.el[a.id] == "blunt" and g >= 2 and shape ~= "kick" then
        K.form("slam", {el = el, pos = K.ahead(pos, yaw, R * 0.66), yaw = yaw, scale = U.clamp(half * 1.1, 0.7, 2.6)})
        K.form("wave", {el = el, pos = K.ahead(pos, yaw, R * 0.66), scale = max(half, R * 0.34)})
        K.burst("dust", K.ahead(pos, yaw, R * 0.66), 0.1, nil, 1)
    else
        combo[f] = not combo[f]
        K.form("arc", {el = el, pos = pos, yaw = yaw, scale = R, clip = half > R * 0.62 and (combo[f] and "wide" or "wideback") or combo[f] and "go" or "back", y = lift})
    end
    if g >= 3 then scar(el, K.ahead(pos, yaw, R * 0.6), max(0.6, half), g) end
end

-- ---- actions
local running = {}                  -- fighters that leave a trail: {f, act, el}
local casts = setmetatable({}, {__mode = "k"})     -- fighter -> its cast mark
local function uncast(f) K.drop(casts[f]) casts[f] = nil end

function Fx.begin(f, act)
    local a = act and act.a
    if not a or act.fx then return end
    act.fx = 1
    uncast(f)
    if a.kind == 2 then K.burst("dust", f.pos, 0.15, nil, 2) table.insert(running, {f, act, "dust"}) return end
    if a.kind ~= 0 then return end
    local g = rung(a)
    if g < 3 then return end
    local el = element(a)
    -- The archetype's circle under the caster through the start-up; never a danger colour's plate (it does not hit).
    if not f.boss or g >= 4 then
        local s = a.startup / 60
        if s >= 0.25 then
            casts[f] = K.form("rune", {el = el, model = "z_" .. (({fire = "sacred", nature = "ki", blunt = "saffron", rage = "saffron", slash = "pierce"})[el] or el), pos = f.pos, scale = ({0, 0, 0.7, 0.95, 1.25})[g] * sz(f), follow = f, y = 0.015, seconds = s + 0.1})
        end
        K.burst("gather_" .. el, f.pos, 0.3, nil, g >= 4 and 3 or 2)
        if g >= 4 then K.light(f.body or f.id, 5, COLOR[el][1], 1.6, s + 0.3, 2) end
    end
end

function Fx.active(f, act)
    local a = act and act.a
    if not a or act.fx == 2 or a.kind ~= 0 then return end
    act.fx = 2
    uncast(f)
    if not K.seen(f.pos) then return end
    local ally = a.at_ally and act.heal_target
    local el, g, pos = element(a), rung(a), ally and ally.pos or f.pos
    local last = a.active / 60
    if a.area_radius > 0 and not a.no_hitbox then
        area(L.area[a.id] or "shockwave", el, pos, area_m(f, a), g, last, yaw_of(f, act))
        if g >= 3 and GLOWS[el] then K.light(pos, area_m(f, a) * 1.6 + 2, COLOR[el][1], GLOWS[el] * 1.6, 0.6, 2) end
    elseif a.reach > 0 and not a.no_hitbox then
        if string.find(a.id or "", "breath", 1, true) then
            local R = reach_m(f, a)
            breath(pos, yaw_of(f, act), R, el, last + 0.12, f)
            if GLOWS[el] then K.light(K.ahead(pos, yaw_of(f, act), R * 0.5), R + 2, COLOR[el][1], GLOWS[el] * 2, last + 0.2, 3) end
        else blow(f, act, a, el, g) end
    end
    if g >= 3 then
        if (a.move_distance or 0) >= 100 then table.insert(running, {f, act, el}) end
        if a.heal > 0 then K.form("pillar", {el = "holy", pos = pos, scale = 0.7}) if a.heal_radius > 0 then K.ring(pos, 0.3, a.heal_radius * PX, "#7fe08a", 0.7, 5) end end
        if a.area_radius <= 0 and a.reach <= 0 and not a.projectile then            -- a stance, a cry, a blessing
            K.form("wave", {el = el, pos = pos, scale = a.buff_radius > 0 and a.buff_radius * PX or 1.2})
            K.burst("hit" .. min(5, g) .. "_" .. el, pos, 1, nil, 2)
        end
    end
end
-- The whole of an action in one call, for whoever has no hooks.
function Fx.action(f, act)
    if type(f) ~= "table" or type(act) ~= "table" then return end       -- main hands the engine's own "action" event to a function of this name too
    if act.phase == "active" then Fx.active(f, act) else Fx.begin(f, act) end
end

-- ---- blows landing
-- What a blow did, over the head of who took it, to the players it concerns only: larger with the rung, red when it is their own blood.
local TEXTS, MAX_TEXTS = {}, 40
local SIZE = {25, 30, 35, 42, 50}
local function text(t, words, color, size, p, up)
    if #TEXTS >= MAX_TEXTS or not K.seen(t.pos) then return end
    local at = {x = t.pos.x + (game.random() - 0.5) * 0.7, y = (t.pos.y or 0) + 1.9 * sz(t) + (up or 0) + game.random() * 0.25, z = t.pos.z + (game.random() - 0.5) * 0.3}
    game.float_text(at, words, {color = color, size = size, seconds = size >= 42 and 1.1 or 0.8, rise = 1.3, player = p})
    table.insert(TEXTS, K.now() + (size >= 42 and 1.1 or 0.8))
end
local function told(s, t, words, color, size)
    local by = s and (s.player or s.owner and type(s.owner) == "number" and s.owner) or nil
    if t.player then text(t, words, color == "#FFFFFF" and "#FF7A68" or color, size, t.player, 0.2) end
    if by and by ~= t.player then text(t, words, color, size, by) end
end
-- What bleeds and burns is added up and told twice a second.
local wounds = {}
local function tick_texts(n)
    for i = #TEXTS, 1, -1 do if TEXTS[i] <= K.now() then table.remove(TEXTS, i) end end
    if n % 15 ~= 0 then return end
    for t, w in wounds do if w.n >= 0.5 and not t.gone then told(w.by, t, tostring(floor(w.n + 0.5)), w.color, 20) end end
    table.clear(wounds)
end
-- The body gives way along the blow and comes back: only the picture moves (fight draws f.nudge).
local KNOCK = {0.09, 0.15, 0.22, 0.3, 0.38}
local function knock(t, dir, g)
    if t.dead or not dir then return end
    local k = KNOCK[g] * (t.boss and 0.35 or 1)
    if t.nudge and t.nudge.k > k then return end
    t.nudge = {x = dir.x, z = dir.z, k = k, left = 5}
end
function Fx.hit(h)
    if not h or h.fx or not h.target or h.damage == 0 and not h.a then return end
    h.fx = true
    local t, s, a = h.target, h.src, h.a or h.action
    if not K.seen(t.pos) then return end
    local g, el = a and rung(a) or 1, h.element or (a and element(a) or "blunt")
    if g >= 4 and (a.rehit_interval or 0) > 0 then g = 3 end          -- many hits: only the first look is the big one
    local dir
    if s and s.pos and s ~= t then
        local x, z = t.pos.x - s.pos.x, t.pos.z - s.pos.z
        local d = math.sqrt(x * x + z * z)
        if d > 0.01 then dir = {x = x / d, y = 0.5, z = z / d} end
    end
    local mine = (s and s.player or t.player) and 1 or 0
    K.burst("hit" .. g .. "_" .. el, t.pos, chest(t), dir, min(3, g + mine - 1))
    if g >= 4 then K.form("wave", {el = el, pos = t.pos, scale = g == 5 and 1.6 or 1.1}) end
    if dir then knock(t, dir, g) end
    -- A white blink of light on the heavy ones, and the caster's or the victim's own view gives a little.
    if g >= 3 then K.light(K.at(t.pos), 2.4 + g * 0.5, "#fff4e0", g * 0.9, 0.12, 1) end
    if g >= 3 or s and s.boss then
        local k = s and s.boss and max(g, 4) or g
        if s and s.player then Cam.punch(s.player, k) end
        if t.player and t ~= s then Cam.punch(t.player, k) end
    end
    local n = floor((h.damage or 0) + 0.5)
    if n > 0 then told(s, t, tostring(n), "#FFFFFF", SIZE[g]) end
end
function Fx.block(h)
    local t = h and h.target or h
    if not t or not t.pos then return end
    local yaw = h.src and h.src.pos and U.yaw({x = h.src.pos.x - t.pos.x, z = h.src.pos.z - t.pos.z}) or t.yaw or 0
    K.burst("block", K.ahead(t.pos, yaw, 0.6), 1.1, U.dir(yaw), 3)
    -- Raised at the last moment: the same rule as sound's.
    local act = t.act
    if t.player and act and act.a.kind == 1 and act.t - act.a.startup <= 4 then Fx.parry(t) told(h.src, t, "Perfect block", "#F6E3A8", 30)
    else told(h.src, t, "Blocked", "#9FC4DC", 22) end
end
function Fx.parry(f) K.form("ward", {el = "stun", pos = f.pos, scale = sz(f), seconds = 0.35, follow = f}) K.burst("block", f.pos, 1.2, nil, 3) end

-- ---- shots
local shots = {}
local function shot_action(s) return s.a or s.action end
local function shot_data(s) return s.p or s.data or DB.ref((shot_action(s) or {}).projectile) end
local function shot_yaw(s) return s.dir and U.yaw(s.dir) or s.yaw or 0 end
local function shot_radius(s, d) return ((s.radius or d.radius or 10) + (d.grow_px_per_second or 0) * (s.age or 0) / 60) * PX end
local ROCK = {blunt = "boulder", nature = "mudball", ice = "iceball", fire = "lavaball"}
local PETS = {owl = {0.9, "bob"}, raven = {0.9, "bob"}, dragon = {0.7, "bob"}, tome = {0.9, "bob"}, wisp = {0.8, "bob"}, wolf = {0.36, "run"}, cat = {0.3, "run"}, bear = {0.42, "run"}, beast = {0.42, "run"}, serpent = {0.22, "bob"}, shade = {0.85, "bob"}}

-- What flies: {entity, height, trail effect or nil}
local function flying(shape, a, el, r, pos, yaw, g)
    local raw, y = L.el[a.id] or el, 1
    local function one(model, scale, o) o = o or {} return K.put{model = "fx_" .. model, pos = pos, y = o.y or y, yaw = yaw, scale = scale, vital = true} end
    local function turning(form, model, scale) return K.form(form, {model = model, pos = pos, y = y, yaw = yaw, scale = scale, vital = true}) end
    local big = 2 * r
    if shape == "arrow" then return one("arrow", max(1.25, big)), y, g >= 3 and "trail_" .. el
    elseif shape == "knife" then return one("knife", max(1.1, big * 1.5)), y, g >= 3 and "trail_" .. el
    elseif shape == "twin_knife" then return one("knife", max(1.4, big * 2)), y, "trail_" .. el
    elseif shape == "spear" then return one((raw == "pierce" or raw == "slash") and "spear" or "shard_" .. el, max(1, big)), y, "trail_" .. el
    elseif shape == "axe" then return turning("turn_spin", "axe", max(0.8, big)), y, g >= 3 and "trail_" .. el
    elseif shape == "shuriken" or shape == "chakram" then return turning("turn_spin", shape, max(1, big / 0.6)), y, "trail_" .. el
    elseif shape == "boulder" then return turning("turn_roll", ROCK[raw] or "boulder", big), max(0.5, r), "dust"
    elseif shape == "fireball" or shape == "missile" then
        local m = (el == "holy" or el == "night" or el == "arcane") and (el == "holy" and "holy" or "night") or "fire"
        return turning("turn_drill", "comet_" .. m, big / 0.48), y, "trail_" .. el
    elseif shape == "crescent" or shape == "roar" then return one("crescent_" .. el, max(0.35, r)), 0.8, "trail_" .. el
    elseif shape == "shard" or shape == "bolt" then return one("shard_" .. el, max(0.8, big * 1.4)), y, "trail_" .. el
    elseif shape == "tornado" then return K.form("tornado", {el = el, pos = pos, scale = r / 0.46, vital = true}), 0, "trail_" .. el
    elseif shape == "palm" then return one("palmhand", max(1.4, big / 0.5)), 0.7, "trail_" .. el
    elseif shape == "glyph" then return K.form("bob", {model = "z_arcane", tilt = {0, 90, 0}, pos = pos, y = y, yaw = yaw, scale = max(0.4, r), vital = true}), y, "trail_" .. el
    elseif shape == "crawl_rune" then return K.form("rune", {el = el, model = "z_" .. (el == "ice" and "ice" or "arcane"), pos = pos, scale = r, vital = true}), 0.03, "trail_" .. el
    elseif shape == "stampede" then return K.form("bob", {model = "pet_beast", clip = "run", pos = pos, yaw = yaw, scale = U.clamp(big / 0.9, 1, 2), vital = true}), 0.42, "dust"
    elseif shape == "chain" then return one("shard_" .. (raw == "holy" and "holy" or "slash"), max(0.6, big)), y, nil
    elseif shape == "roots" or shape == "fissure" or shape == "vine" then return K.put{pos = pos, vital = true}, 0, nil
    elseif shape == "beam" then return one("orb_" .. el, min(big, 1.3) / 0.6), y, nil end
    return one("orb_" .. el, big / 0.6), y, "trail_" .. el
end

-- What strikes a spot and is soon over.
local function strike(shape, a, el, pos, R, g, seconds)
    local raw = L.el[a.id] or el
    if shape == "arrow_rain" then K.form("rain", {model = raw == "arcane" and "shard_arcane" or "arrow", pos = pos, scale = R, clip = seconds > 1 and "loop" or "go", seconds = max(1, seconds), vital = true})
    elseif shape == "meteor" then K.form("meteor", {model = raw == "holy" and "orb_holy" or raw == "ice" and "iceball" or "lavaball", pos = pos, scale = max(0.8, R), piece = 0.9, vital = true}) K.form("spikes", {el = raw == "holy" and "holy" or "fire", pos = pos, scale = R})
    elseif shape == "lightning" then
        K.form("zap", {el = el, pos = pos, scale = max(1, R)}) K.form("nova", {el = el, pos = pos, scale = R}) K.light(pos, R + 4, COLOR[el][2], 3, 0.25, 3)
    elseif shape == "flames" then K.form("flames", {el = el, pos = pos, scale = R, seconds = max(0.7, seconds), vital = true})
    elseif shape == "thorns" then K.form("spikes", {el = raw, pos = pos, scale = R, vital = true})
    elseif shape == "clap" then K.form("nova", {el = el, pos = pos, scale = R}) K.form("wave", {el = el, pos = pos, scale = R})
    elseif shape == "rune" then K.form("rune", {el = el, model = "z_" .. (el == "rage" and "sacred" or el), pos = pos, scale = R, seconds = max(0.7, seconds), vital = true})
    else K.form("pillar", {el = el, pos = pos, scale = R, vital = true}) K.form("wave", {el = el, pos = pos, scale = R}) end
    K.burst("hit" .. min(5, g + 1) .. "_" .. el, pos, 0.4, nil, 2)
end

-- Zones that lie. Their plate ends in a rim exactly where they hit.
local ZONE = {
    fire = {plate = "fire", over = "flames"}, ice = {plate = "ice"}, nature = {plate = "nature"}, holy = {plate = "holy"}, arcane = {plate = "arcane"}, lightning = {plate = "lightning", zaps = true},
    sacred = {plate = "sacred"}, ki = {plate = "ki"}, blunt = {plate = "blunt"}, rage = {plate = "rage"}, night = {plate = "night"}, saffron = {plate = "saffron"}, slash = {plate = "slash"}, pierce = {plate = "pierce"},
    heal = {plate = "heal", el = "nature"}, brambles = {plate = "nature", over = "spikes", el = "nature"}, consecration = {plate = "holy", over = "ward", el = "holy"},
    black_hole = {hole = true, el = "arcane"}, clock = {clock = true, el = "sacred"}, storm = {plate = "lightning", zaps = true, el = "lightning"}, frost = {plate = "ice", over = "spikes", el = "ice"}, caltrops = {plate = "pierce", over = "spikes", el = "blunt"},
}
local KIND = {thorns = "brambles", lightning = "storm", clock = "clock"}
local function zone_kind(a, d, el)
    local id = a.id or ""
    if string.find(L.stage[id] or "", "blackhole", 1, true) or string.find(id, "black_hole", 1, true) then return "black_hole" end
    if (d.heal_pulse or 0) > 0 and (a.damage or 0) <= 1 and a.damage_percent == 100 and (d.max_hits or 1) <= 1 then return "heal" end
    if (d.hyperarmor_percent or 0) > 0 then return "consecration" end
    local shape = L.shot[id]
    if shape == "thorns" and (el == "ice") then return "frost" end
    if KIND[shape or ""] and not (shape == "thorns" and el ~= "nature") then return KIND[shape] end
    return ZONE[L.el[id] or ""] and not STEEL[L.el[id]] and L.el[id] or el
end
local PLATE_Y = 0
local function plate_y() PLATE_Y = (PLATE_Y + 0.003) % 0.024 return 0.02 + PLATE_Y end      -- plates that overlap must not flicker

local zones = {}
function Fx.zone(s)
    if shots[s] or zones[s] then return end
    local a, d = shot_action(s) or {}, shot_data(s) or {}
    local el = element(a)
    local kind = s.look and ZONE[s.look] and s.look or zone_kind(a, d, el)
    -- Red ground means danger: a player's own snare lies on bone-coloured plates, with iron on it.
    if kind == "rage" and s.owner and s.owner.team == "kingdom" then kind = "caltrops" end
    local Z = ZONE[kind]
    local R = shot_radius(s, d)
    local z = {s = s, R = R, el = Z.el or el, Z = Z, kind = kind, t = game.random() * 0.5, y = plate_y()}
    zones[s] = z
    if Z.hole then z.id = K.form("vortex", {pos = s.pos, scale = R, vital = true})
    elseif Z.clock then z.id = K.form("clock", {pos = s.pos, scale = R, vital = true})
    else z.id = K.grower("z_" .. Z.plate, s.pos, z.y, R) end
    if Z.over then z.over = K.form(Z.over, {el = z.el, pos = s.pos, scale = Z.over == "ward" and min(R, 2.2) or R, clip = "loop", vital = true}) end
    if GLOWS[z.el] then z.light = K.light(s.pos, R * 1.3 + 1.5, COLOR[z.el][1], GLOWS[z.el], 30, 2) end
    K.form("wave", {el = z.el, pos = s.pos, scale = R})
    return z
end
local function end_zone(s)
    local z = zones[s]
    if not z then return end
    zones[s] = nil
    K.drop(z.id) K.drop(z.over)
    if z.light then game.unmark(z.light) end
    K.burst("gather_" .. z.el, z.last or s.pos, 0.3, nil, 1)
end

function Fx.shot(s)
    if not s or shots[s] or zones[s] then return end
    local a, d = shot_action(s), shot_data(s)
    if not a or not d or s.quiet then return end
    local el, g, yaw = element(a), rung(a), shot_yaw(s)
    local r = shot_radius(s, d)
    local shape = L.shot[a.id] or (d.speed > 0 and "orb" or "pillar")
    local seconds = (s.life or d.lifetime or 60) / 60
    if d.motion ~= 0 or d.familiar or d.shade then            -- round its owner or on the hunt
        local pet = d.shade and "shade" or (d.familiar_look or "") ~= "" and d.familiar_look
        local x = {s = s, r = r, el = el, orbit = true}
        if pet and PETS[pet] then
            x.id, x.y = K.form("bob", {model = "pet_" .. pet, clip = PETS[pet][2] == "run" and "run" or "loop", pos = s.pos, y = PETS[pet][1], yaw = yaw, scale = pet == "shade" and 1 or max(1, 2 * r), vital = true}), PETS[pet][1]
            x.trail = "trail_" .. el
            K.burst("gather_" .. el, s.pos, 0.4, nil, 2)
        else x.id, x.y, x.trail = flying(shape, a, el, r, s.pos, yaw, g) end
        shots[s] = x
        return
    end
    if d.speed <= 0 and d.burst_radius > 0 then               -- a bomb on its fuse: the ring is what it will hit
        local x = {s = s, r = r, el = el, y = r, bomb = d.burst_radius * PX, rock = ROCK[L.el[a.id] or ""] or "lavaball"}
        if d.rain_count > 0 then x.falls = 18                 -- it comes down on its mark
        else x.id = K.form("turn_roll", {model = x.rock, pos = s.pos, y = r, scale = max(0.5, 2 * r), vital = true}) end
        shots[s] = x
        x.tell = Fx.telegraph({kind = "circle", pos = s.pos, radius = d.burst_radius, ticks = s.left or d.lifetime, owner = s, at = s})
        return
    end
    if d.speed <= 0 then
        if s.zone or seconds >= 1.5 then return Fx.zone(s) end
        strike(shape, a, el, s.pos, r, g, seconds)
        scar(el, s.pos, r, g)
        return
    end
    local x = {s = s, r = r, el = el, g = g, shape = shape, from = K.at(s.pos), bomb = d.burst_radius > 0 and d.burst_radius * PX or nil}
    x.id, x.y, x.trail = flying(shape, a, el, r, s.pos, yaw, g)
    if shape == "stampede" and r > 1.2 then                    -- a herd as wide as what it tramples
        x.herd = {}
        for i, k in {-0.75, -0.38, 0.4, 0.78} do
            local back = -0.8 - i % 2 * 1.3
            x.herd[i] = {K.form("bob", {model = "pet_beast", clip = "run", pos = K.ahead(s.pos, yaw, back, k * r), yaw = yaw, scale = 1.4 + i % 3 * 0.25, vital = true}), back, k * r}
        end
    end
    if g >= 3 and GLOWS[el] and x.id then x.light = K.light(x.id, 3 + r * 4, COLOR[el][1], GLOWS[el] * 1.4, seconds + 0.2, g) end
    if x.id and not K.seen(s.pos) then x.trail = nil end
    shots[s] = x
end
-- A blast round a point: a bomb, a burst at the end of something.
function Fx.blast(src, pos, px, a)
    if not a or not K.seen(pos) then return end
    local el = element(a)
    local shape = L.area[a.id] or (el == "ice" and "frost" or el == "nature" and "thorns" or (el == "fire" or el == "blunt") and "quake" or "nova")
    if px <= 0 then return end
    area(shape, el, pos, px * PX, max(2, min(4, rung(a))), 0, 0)
    if GLOWS[el] then K.light(pos, px * PX * 1.5 + 2, COLOR[el][1], 2, 0.35, 2) end
end
function Fx.shot_end(s, why)
    end_zone(s)
    local x = shots[s]
    if not x then return end
    shots[s] = nil
    local pos = s.pos or x.last
    if x.light then game.unmark(x.light) end
    K.drop(x.id)
    for _, h in x.herd or {} do K.drop(h[1]) end
    if x.bomb then return end                                  -- Fx.blast shows it
    if x.g and x.g >= 3 then K.form("nova", {el = x.el, pos = pos, y = x.y > 0.4 and 0.4 or 0, scale = U.clamp(x.r * 1.3, 0.6, 2.4)}) K.burst("hit3_" .. x.el, pos, x.y, nil, 2)
    else K.burst("hit1_" .. x.el, pos, x.y, nil, 1) end
end
local function tick_shots(n)
    for s, x in shots do
        if s.gone or s.dead or s.over then Fx.shot_end(s, "gone") continue end
        local pos = s.pos
        if not pos then continue end
        if x.falls and s.left and s.left <= x.falls then x.falls = nil K.form("meteor", {model = x.rock, pos = pos, scale = max(0.9, x.bomb * 0.7), vital = true}) end
        local last = x.last
        local moved = not last or last.x ~= pos.x or last.z ~= pos.z
        if moved then
            local yaw = x.orbit and last and U.yaw({x = pos.x - last.x, z = pos.z - last.z}) or shot_yaw(s)
            K.shift(x.id, pos, x.y, yaw)
            for _, h in x.herd or {} do K.shift(h[1], K.ahead(pos, yaw, h[2], h[3]), x.y, yaw) end
            local shape = x.shape
            if shape == "beam" or shape == "chain" or shape == "roots" or shape == "fissure" or shape == "vine" then
                -- A wide beam is several strands side by side, higher in the middle.
                local rows = shape == "beam" and U.clamp(math.ceil(2 * x.r / 1.1), 1, 5) or 1
                local wide = 2 * x.r / rows
                local step = shape == "beam" and 1.7 * max(1, wide / 0.25) or max(0.5, x.r * 1.3)
                x.laid = x.laid or x.from
                local d = rows > 1 and U.dist(pos, x.from) - U.dist(x.laid, x.from) or U.dist(pos, x.laid)
                if d >= (rows > 1 and step * 0.3 or step) then
                    if shape == "beam" then
                        for i = 1, rows do
                            local side = ((i - 0.5) / rows - 0.5) * 2 * x.r
                            K.put{model = "fx_beam_" .. x.el, pos = K.ahead(x.laid, yaw, step / 2, side), y = rows > 1 and 0.3 * math.cos(side / x.r * 1.57) - 0.15 or max(0.05, 1 - wide / 2), yaw = yaw, scale = wide / 0.25, seconds = 0.3}
                        end
                    elseif shape == "chain" then
                        K.beam(K.at(x.from, 1), K.at(pos, 1), COLOR[x.el][1], 0.1, 7)
                    else K.form("spikes", {el = shape == "fissure" and "blunt" or "nature", pos = pos, scale = x.r, yaw = game.random() * 6}) end
                    x.laid = rows > 1 and K.ahead(x.laid, yaw, step) or K.at(pos)
                end
            elseif x.trail and (n + (x.g or 0)) % (x.g and x.g >= 3 and 2 or 3) == 0 then K.burst(x.trail, pos, x.y, nil, 1) end
            x.last = K.at(pos)
        end
    end
    for s, z in zones do
        if s.gone or s.dead or s.over then end_zone(s) continue end
        local d = shot_data(s) or {}
        local R = shot_radius(s, d)
        if math.abs(R - z.R) > z.R * 0.06 and z.Z.plate then            -- it grows: so does its plate
            z.R = R
            K.size(z.id, "z_" .. z.Z.plate, R)
            if z.over then K.drop(z.over) z.over = K.form(z.Z.over, {el = z.el, pos = s.pos, scale = z.Z.over == "ward" and min(R, 2.2) or R, clip = "loop", vital = true}) end
        end
        if s.pos and (not z.last or z.last.x ~= s.pos.x or z.last.z ~= s.pos.z) then
            if z.last then K.shift(z.id, s.pos, z.Z.plate and z.y or 0) K.shift(z.over, s.pos, 0) end
            z.last = K.at(s.pos)
        end
        z.t += 1 / 30
        if z.t > (z.Z.zaps and 0.6 or 0.8) then
            z.t = game.random() * 0.2
            local q = K.ahead(s.pos, game.random() * 6.28, math.sqrt(game.random()) * z.R * 0.75)
            if z.Z.zaps then K.form("zap", {el = "lightning", pos = q, scale = 1.1}) K.burst("hit1_lightning", q, 0.2, nil, 1)
            else K.burst("zone_" .. z.el, q, 0.1, nil, 1) end
        end
    end
end

-- ---- warnings: the ground a blow will hit, filling up until it lands
local tells = {}
local LANE_MAX = 360                   -- the longest lane painted, as in the original
local CONES = {20, 40, 70, 100, 200}
-- Lanes are laid with square-cut tiles, so any length keeps its true width.
local lane
function lane(t, kind, pos, yaw, L_, W, y, seconds)
    if L_ < W then pos, yaw, L_, W = K.ahead(pos, yaw, L_ / 2, -W / 2), yaw + math.pi / 2, W, L_ end
    -- A tile can be 4 m wide at most (a larger one is cut by the engine's size limit and sinks into the floor): a wide lane is several side by side.
    if W > 3.5 then
        local rows = math.ceil(W / 3.5)
        for r = 1, rows do lane(t, kind, K.ahead(pos, yaw, 0, ((r - 0.5) / rows - 0.5) * W), yaw, L_, W / rows, y, seconds) end
        return
    end
    local at_, left = 0, L_ / W
    for _, k in {8, 4, 2, 1} do
        while left >= k do
            table.insert(t.ids, K.put{model = "fx_" .. kind .. "_lane" .. k, pos = K.ahead(pos, yaw, (at_ + k / 2) * W), y = y, yaw = yaw, scale = W / 0.25, seconds = seconds, vital = true, flat = true})
            at_ += k
            left -= k
        end
    end
    if left > 0.03 then table.insert(t.ids, K.put{model = "fx_" .. kind .. "_lane1", pos = K.ahead(pos, yaw, L_ - W / 2), y = y - 0.004, yaw = yaw, scale = W / 0.25, seconds = seconds, vital = true, flat = true}) end
end
-- t = {kind = "circle"|"box"|"cone"|"ring", pos (metres), dir, radius, reach, half, inner (px), ticks (60 a second), follow = fighter, owner = anything whose end ends it, look = "ally"}
-- Returns a handle for Fx.untell.
function Fx.telegraph(t)
    if not t then return end
    if t.owner and t.owner.siege and t.owner.siege.side == 1 then return end     -- one's own soldiers in a battle: red ground means danger
    local q = type(t.shape) == "table" and t.shape or t
    local kind, pos = q.kind, q.pos
    local seconds = (t.left or t.ticks or 60) / 60
    if not pos or not K.seen(pos) then return end
    local dir = q.dir
    local yaw = type(dir) == "table" and U.yaw(dir) or type(dir) == "number" and dir or 0
    local x = {t = t, kind = kind, pos = pos, yaw = yaw, ids = {}, start = K.now(), seconds = seconds, follow = t.follow, owner = t.owner, act = t.act, at = t.at, y = 0.05 + (#tells % 6) * 0.004}
    local ally = t.look == "ally" or t.look == "heal" or t.look == "safe"
    local keep = seconds + 0.05
    if kind == "box" then
        x.reach, x.half = min(LANE_MAX, q.reach) * PX, max(0.05, q.half * PX)
        lane(x, "warn", pos, yaw, x.reach, x.half * 2, x.y, keep)
        x.fill = K.put{model = "fx_fill_lane8", pos = pos, y = x.y + 0.03, yaw = yaw + math.pi / 2, scale = x.half, seconds = keep, vital = true}   -- a bar across the lane that runs to its end
        x.thick = 0.25 * x.half
    elseif kind == "cone" then
        x.reach = (q.reach or q.radius) * PX
        local share = q.cone and q.cone / 100 or q.half and q.half > 0 and (q.half <= 4 and q.half or q.half * PX / x.reach) or 0.4       -- to each side, of its length
        local want, best = share * 100, 40
        for _, c in CONES do if math.abs(c - want) < math.abs(best - want) then best = c end end
        x.cone, x.unit = best, best == 200 and 2 or 1
        table.insert(x.ids, K.put{model = "fx_warn_cone" .. best, pos = K.ahead(pos, yaw, x.reach / 2), y = x.y, yaw = yaw, scale = x.reach * x.unit, seconds = keep, vital = true, flat = true})
        x.fill = K.grower("fill_cone" .. best, pos, x.y + 0.03, 0.05, keep, yaw)
    else
        x.R = q.radius * PX
        table.insert(x.ids, K.put{model = "fx_" .. (kind == "ring" and "warn_ring" or ally and "ally_disc" or "warn_disc"), pos = pos, y = x.y, scale = x.R, seconds = keep, vital = true, flat = true})
        if kind == "ring" then
            local inner = (q.inner or q.half and max(0, q.radius - q.half) or 0) * PX
            if inner > 0 then table.insert(x.ids, K.put{model = "fx_warn_ring", pos = pos, y = x.y, scale = inner, seconds = keep, vital = true, flat = true}) end
            K.ring(pos, inner, x.R, "#ff3020", seconds, 5)
        elseif not ally then x.fill = K.grower("fill_disc", pos, x.y + 0.03, 0.05, keep) end
    end
    table.insert(tells, x)
    return x
end
function Fx.untell(x)
    for i = #tells, 1, -1 do if tells[i] == x then table.remove(tells, i) end end
    if x then for _, id in x.ids do K.drop(id) end K.drop(x.fill) end
end
local function tick_tells(n)
    for i = #tells, 1, -1 do
        local x = tells[i]
        local k = min(1, (K.now() - x.start) / max(0.05, x.seconds))
        local o, f = x.owner, x.follow
        if k >= 1 or (o and (o.gone or o.dead)) or (f and (f.gone or f.dead)) or (x.act and (f or o) and (f or o).act ~= x.act) then Fx.untell(x) continue end
        if x.at and x.at.pos and (x.at.pos.x ~= x.pos.x or x.at.pos.z ~= x.pos.z) then           -- a mark that walks with its prey
            x.pos = K.at(x.at.pos)
            for _, id in x.ids do K.shift(id, x.pos, x.y) end
            K.shift(x.fill, x.pos, x.y + 0.03)
        end
        if x.kind == "box" then
            K.shift(x.fill, K.ahead(x.pos, x.yaw, max(x.thick, x.reach - x.thick) * k), x.y + 0.03)
        elseif x.fill and n % 2 == 0 then
            if x.kind == "cone" then K.shift(x.fill, K.ahead(x.pos, x.yaw, x.reach * k / 2), x.y + 0.03) K.size(x.fill, "fill_cone" .. x.cone, x.reach * x.unit * k)
            else K.size(x.fill, "fill_disc", x.R * k) end
        end
    end
end
-- ---- what clings to a fighter: buffs, statuses, stars, guards
local auras = setmetatable({}, {__mode = "k"})     -- fighter -> id -> {mark, entity}
local QUIET = {staggered = true, knockback = true, interrupted = true, challenged = true}
function Fx.buff(f, b)
    b = type(b) == "string" and DB.get("statuses/" .. b) or b
    local id = b and b.id
    if not f or not id or id == "" or QUIET[id] then return end
    local m = auras[f]
    if not m then m = {} auras[f] = m end
    if m[id] then return end
    if id == "stunned" then return Fx.stun(f) end
    local n = 0
    for _ in m do n += 1 end
    local status = L.status[id] ~= nil
    if n >= (f.player and 3 or 1) then return end
    local el = L.status[id] or L.buff[id] or L.el[id] or "rage"
    if not COLOR[el] then el = "rage" end
    local x = {}
    m[id] = x
    if b.rooted or id == "rooted" then x.id = K.form("spikes", {el = "nature", pos = f.pos, scale = 0.75 * sz(f), clip = "loop", follow = f, seconds = 12})
    elseif (b.absorb_percent or 0) > 0 then x.id = K.form("ward", {el = el, pos = f.pos, scale = sz(f), follow = f, seconds = 30}) end
    x.el, x.t, x.every = el, 0, status and 9 or 13
    if not status then K.form("wave", {el = el, pos = f.pos, scale = 1.1}) end
end
function Fx.unbuff(f, id)
    id = type(id) == "table" and id.id or id
    local x = auras[f] and auras[f][id]
    if x then auras[f][id] = nil K.drop(x.id) end
end
local stars = setmetatable({}, {__mode = "k"})
function Fx.stun(f, ticks60)
    if not f or not f.pos then return end
    if K.has(stars[f]) then K.keep(stars[f], (ticks60 or 90) / 60) return end
    stars[f] = K.form("stars", {pos = f.pos, y = 2 * sz(f), scale = sz(f), seconds = (ticks60 or 90) / 60, follow = f})
end
function Fx.unstun(f) K.drop(stars[f]) stars[f] = nil end
local function tick_auras(n)
    for f, m in auras do
        if f.gone or f.dead then
            for _, x in m do K.drop(x.id) end
            auras[f] = nil
        elseif (n + (f.id or 0)) % 3 == 0 and f.pos and K.seen(f.pos) then
            for id, x in m do
                if f.buffs and f.buffs[id] == nil and x.old then m[id] = nil K.drop(x.id) continue end
                x.old = true
                x.t += 3
                if x.t >= x.every then x.t = 0 K.burst("mote_" .. x.el, f.pos, 0.5, nil, f.player and 2 or 1) end
            end
            if next(m) == nil then auras[f] = nil end
        end
    end
end

-- ---- life and death
function Fx.heal(f, n, src)
    if not f or not f.pos or (n or 1) <= 0 then return end
    K.burst("heal", f.pos, 0.4, nil, f.player and 2 or 1)
    if (n or 0) >= max(1, (f.max_hp or 0) * 0.01) then              -- a trickle is not told
        if f.player then text(f, "+" .. floor(n + 0.5), "#7AE08A", 25, f.player) end
        if src and src.player and src ~= f then text(f, "+" .. floor(n + 0.5), "#7AE08A", 25, src.player) end
    end
end
function Fx.level(f)
    f = type(f) == "number" and {id = f, pos = game.entity(f).pos} or f
    K.burst("level", f.pos, 0.2, nil, 3)
    K.form("pillar", {el = "holy", pos = f.pos, scale = 0.9}) K.form("wave", {el = "holy", pos = f.pos, scale = 2.4})
    K.light(f.body or f.id, 7, "#ffe08a", 2.5, 1.4, 3)
end
local tombs = setmetatable({}, {__mode = "k"})
function Fx.ko(f)
    if not f or not f.pos then return end
    uncast(f) Fx.unstun(f)
    K.burst("ko", f.pos, 0.6, nil, f.player and 3 or 1)
    if f.boss then K.form("nova", {el = "rage", pos = f.pos, scale = 4}) K.form("wave", {el = "holy", pos = f.pos, scale = 6}) K.burst("hit5_holy", f.pos, 1.5, nil, 3) K.light(f.pos, 12, "#ffe08a", 3, 1.2, 3) end
end
-- A fallen player's stone, until Fx.revive or the fighter is gone.
function Fx.tomb(f) if f and f.pos and not K.has(tombs[f]) then tombs[f] = K.put{model = "fx_tomb", pos = f.pos, yaw = math.pi / 2, scale = 1.1, vital = true} K.burst("dustbig", f.pos, 0.2, nil, 2) end return tombs[f] end
function Fx.untomb(f) K.drop(tombs[f]) tombs[f] = nil end
function Fx.revive(f)
    Fx.untomb(f)
    if not f or not f.pos then return end
    K.form("pillar", {el = "holy", pos = f.pos, scale = 1.1}) K.form("wave", {el = "holy", pos = f.pos, scale = 2})
    K.burst("heal", f.pos, 0.3, nil, 3) K.light(f.pos, 7, "#ffe08a", 2.5, 1, 3)
end

-- ---- a god's and a boss's own
-- A ring of fire closing in: the same `key` again moves it. R in metres; nil puts it out. The flames stand on the edge that hurts.
local rings = {}
function Fx.ring_fire(key, pos, R, el)
    local r = rings[key]
    if not R then
        if r then for _, id in r.ids do K.drop(id) end rings[key] = nil end
        return
    end
    if not r then
        r = {ids = {}, n = U.clamp(floor(R * 6.283 / 2.2), 10, 28), t = 0}
        rings[key] = r
        for i = 1, r.n do r.ids[i] = K.form("fireline", {el = el or "fire", pos = K.ahead(pos, i / r.n * 6.283, R), yaw = i / r.n * 6.283, scale = 1.15, vital = true}) end
        r.R = R
    elseif math.abs(R - r.R) > 0.04 then
        r.R = R
        for i, id in r.ids do K.shift(id, K.ahead(pos, i / r.n * 6.283, R), 0, i / r.n * 6.283) end
    end
end
-- A floor that burns but for its islands: the plates, and flames here and there while it lasts. Returns the ids; Fx.floor_out(ids).
function Fx.floor_fire(pos, R, islands, island_r, look)
    local ids = {}
    local plate = look == "frost" and "blizzard" or look == "bog" and "bog" or "embers"
    table.insert(ids, K.plate("z_" .. plate, pos, 0.015, R, nil, true))
    for _, p in islands or {} do table.insert(ids, K.plate("z_island", p, 0.04, island_r, nil, true)) end
    if plate == "embers" then
        for i = 1, 9 do
            local q = K.ahead(pos, i * 2.4, R * math.sqrt(i / 10))
            local free = true
            for _, p in islands or {} do if U.dist(p, q) < island_r + 1 then free = false end end
            if free then table.insert(ids, K.form("flames", {el = "fire", pos = q, scale = 1, vital = true})) end
        end
    end
    return ids
end
function Fx.floor_out(ids) for _, id in ids or {} do K.drop(id) end end
-- A breath: tongues of the element streaming through the cone that hits (0.4 as wide as long to each side).
function Fx.breath(pos, dir, reach_px, el, seconds, follow)
    breath(pos, type(dir) == "table" and U.yaw(dir) or dir, reach_px * PX, el or "fire", seconds or 0.6, follow)
end
-- A beam from a to b, `width` metres wide, for `seconds`: glowing pieces, as wide as it hits.
function Fx.beam(a, b, width, el, seconds)
    local d, yaw = U.dist(a, b), U.yaw({x = b.x - a.x, z = b.z - a.z})
    -- A wide one is several strands side by side, higher in the middle, so that it is as wide as what it hits and no wall.
    local rows = U.clamp(math.ceil(width / 1.1), 1, 5)
    local w = width / rows
    local s = w / 0.25
    local step = 1.88 * s
    local n = min(max(1, math.ceil(d / step)), 14)
    for r = 1, rows do
        local side = ((r - 0.5) / rows - 0.5) * width
        local y = rows > 1 and 0.3 * math.cos(side / width * 3.14) - 0.15 or max(0.05, 1 - w / 2)
        for i = 1, n do K.put{model = "fx_beam_" .. (el or "arcane"), pos = K.ahead(a, yaw, min((i - 0.5) * step, max(d - step / 2, step / 2)), side), y = y, yaw = yaw, scale = s, seconds = seconds or 0.3, vital = true} end
    end
end
-- Lightning jumping from one to the next.
function Fx.chain(list, el)
    local c = COLOR[el or "lightning"]
    for i = 2, #list do
        local a, b = list[i - 1], list[i]
        K.bolt(a.pos and mid(a) or a, b.pos and mid(b) or b, c[1], c[2], 0.22, 8)
    end
end
-- From one place on the ground to another, breast high.
function Fx.arc(a, b, what)
    if not K.seen(a) and not K.seen(b) then return end
    local el = type(what) == "string" and what or element(what)
    Fx.chain({K.at(a, 1.05), K.at(b, 1.05)}, el)
end
-- A chain between two who are bound together.
function Fx.tether(f, t, ticks60) game.beam(f.body or f.id, t.body or t.id, {color = "#f2c14e", size = 6, seconds = ticks60 / 60}) end
-- Easier to hurt for a while (a boss's opening), or hunted.
function Fx.mark(f, ticks60) K.form("rune", {el = "holy", model = "z_pierce", pos = f.pos, scale = max(0.9, (f.radius or 25) * PX * 1.4), y = 0.03, follow = f, seconds = (ticks60 or 120) / 60}) end

-- Rubble and rifts that stand in the way (a boss's ice wall has its own look).
local stood = setmetatable({}, {__mode = "k"})
function Fx.wall(w)
    if w.half * 2 / PX > 30 and w.kind ~= "rubble" then return end
    local ids, d = {}, U.dist(w.a, w.b)
    if w.kind == "rubble" then
        ids[1] = K.put{model = "fx_boulder", pos = w.a, y = -0.1 * w.half, scale = w.half * 2, yaw = game.random() * 6, vital = true}
        K.burst("dustbig", w.a, 0.3, nil, 2)
    else
        local n = max(1, floor(d / 0.8 + 0.5))
        for i = 1, n do ids[i] = K.form("spikes", {el = "blunt", clip = "loop", pos = {x = U.lerp(w.a.x, w.b.x, (i - 0.5) / n), y = w.a.y, z = U.lerp(w.a.z, w.b.z, (i - 0.5) / n)}, scale = 0.5, pieces = 8, seconds = w.left / 60, vital = true}) end
    end
    stood[w] = ids
end
function Fx.wall_end(w) for _, id in stood[w] or {} do K.drop(id) end stood[w] = nil end

-- One look by name at a spot: events of bosses, chests, doors, NPCs.
local NAMED = {
    blink = {"nova", "night", 1.2, "ko"}, boss_phase = {"wave", "rage", 5, "hit5_rage"}, boss_ramp = {"wave", "fire", 3, "hit3_fire"}, egg_hatch = {"nova", "fire", 1, "hit2_fire"}, frozen = {"spikes", "ice", 1, "hit3_ice"},
    molt = {"wave", "nature", 2, "zone_nature"}, plague = {"wave", "nature", 2.5, "zone_nature"}, shatter = {"nova", "ice", 1.6, "hit4_ice"}, mirror = {"nova", "arcane", 1.4, "gather_arcane"}, ring_start = {"wave", "fire", 8, "hit5_fire"},
    floor_start = {"wave", "fire", 6, "hit5_fire"}, ice_wall = {"wave", "ice", 2, "hit3_ice"}, hunted = {"wave", "rage", 1.2, "hit2_rage"}, heat_vent = {"flames", "fire", 1.4, "hit4_fire"}, raise_fallen = {"pillar", "night", 1.2, "gather_night"},
    sacrifice = {"pillar", "rage", 1, "hit4_rage"}, banner_bearer = {"pillar", "rage", 1, "gather_rage"}, phase_start = {"wave", "rage", 6, "hit4_rage"}, phase_done = {"wave", "holy", 7, "hit5_holy"}, phase_rest = {"pillar", "holy", 1.5, "heal"},
    death_burst = {"nova", "nature", 2, "hit4_nature"}, beam = {"wave", "arcane", 1, "hit3_arcane"}, strike_ = {"wave", "blunt", 1.5, "dustbig"},
    chest = {"pillar", "holy", 0.9, "level"}, level_up = {"pillar", "holy", 1, "level"}, heal = {"wave", "nature", 1.4, "heal"}, spawn = {"pillar", "night", 0.8, "ko"}, waypoint = {"pillar", "arcane", 1.2, "gather_arcane"}, build = {"wave", "holy", 2.5, "dustbig"},
    potion = {nil, nil, 0, "heal"}, coins = {nil, nil, 0, "hit2_holy"}, dust = {nil, nil, 0, "dustbig"}, door = {nil, nil, 0, "dustbig"}, explosion = {"quake", "fire", 2.2, "hit5_fire"}, trap = {"spikes", "blunt", 0.8, "dust"},
}
-- The bosses' many other moments, by a word in their name (first match). Small on purpose: what they hit is painted by the telegraphs.
local WORDS = {
    {"_warn", {nil, nil, 0, "dust"}}, {"_aim", {nil, nil, 0, "dust"}}, {"_start", {nil, nil, 0, "dustbig"}}, {"_end", {nil, nil, 0, "dust"}},
    {"larva", {"nova", "nature", 0.9, "hit2_nature"}}, {"egg_", {"nova", "nature", 0.9, "hit2_nature"}}, {"moss", {"nova", "nature", 0.9, "hit2_nature"}}, {"spray", {"nova", "nature", 1, "hit2_nature"}},
    {"_broken", {"nova", "blunt", 1, "hit3_blunt"}}, {"_cut", {"nova", "slash", 0.9, "hit3_slash"}}, {"_eaten", {"nova", "rage", 0.9, "hit3_rage"}},
    {"tide", {"wave", "ice", 1.5, "hit3_ice"}}, {"ice_", {"wave", "ice", 1.2, "hit3_ice"}},
    {"fires_out", {nil, nil, 0, "dustbig"}}, {"fire_out", {nil, nil, 0, "dustbig"}}, {"fire_", {"flames", "fire", 0.9, "hit3_fire"}}, {"vent", {"flames", "fire", 0.9, "hit3_fire"}}, {"boil", {"flames", "fire", 1, "hit3_fire"}}, {"burn", {"flames", "fire", 0.9, "hit3_fire"}},
    {"arc", {"nova", "lightning", 1, "hit3_lightning"}}, {"pylon", {"nova", "lightning", 1, "hit3_lightning"}},
    {"raised", {"pillar", "night", 1, "gather_night"}}, {"grave", {"pillar", "night", 1, "gather_night"}}, {"shadow", {"nova", "night", 1, "hit2_night"}}, {"bones", {"nova", "night", 1, "hit2_night"}}, {"ink", {"nova", "night", 1, "hit2_night"}},
    {"rage", {"wave", "rage", 1.4, "hit3_rage"}}, {"bond", {"nova", "rage", 1, "hit2_rage"}}, {"banner", {"pillar", "rage", 1, "gather_rage"}}, {"heart_open", {"pillar", "rage", 1.2, "hit3_rage"}},
    {"verdict", {"pillar", "arcane", 1.1, "gather_arcane"}}, {"song", {"wave", "arcane", 1.4, "gather_arcane"}}, {"lullaby", {"wave", "arcane", 1.4, "gather_arcane"}}, {"chant_beat", {"wave", "arcane", 1.4, "gather_arcane"}},
    {"coin", {nil, nil, 0, "hit2_holy"}}, {"reforged", {"pillar", "fire", 1, "hit3_fire"}}, {"anvil", {"wave", "fire", 1.4, "hit3_fire"}},
    {"land", {"wave", "blunt", 1.4, "dustbig"}}, {"crash", {"wave", "blunt", 1.6, "dustbig"}}, {"slam", {"wave", "blunt", 1.6, "dustbig"}}, {"crush", {"wave", "blunt", 1.4, "dustbig"}}, {"erupt", {"wave", "blunt", 1.6, "dustbig"}}, {"quake", {"wave", "blunt", 1.4, "dustbig"}},
    {"strike", {"wave", "blunt", 1.4, "dustbig"}}, {"struck", {"wave", "blunt", 1.4, "dustbig"}}, {"cavein", {"wave", "blunt", 1.4, "dustbig"}}, {"heave", {"wave", "blunt", 1.4, "dustbig"}}, {"rock", {"wave", "blunt", 1.2, "dustbig"}}, {"boulder", {"wave", "blunt", 1.2, "dustbig"}},
}
local function by_word(name)
    for _, w in WORDS do if string.find(name, w[1], 1, true) then NAMED[name] = w[2] return w[2] end end
end
function Fx.at(name, pos, dir, scale)
    if not pos then return end
    local x = NAMED[name] or string.sub(name, 1, 7) == "strike_" and NAMED.strike_ or not COLOR[name] and by_word(name)
    if not x then
        if COLOR[name] then K.form("nova", {el = name, pos = pos, scale = scale or 1.2}) K.burst("hit3_" .. name, pos, 0.8, dir, 2) end
        return
    end
    local s = (scale or 1) * x[3]
    if x[1] == "quake" then area("quake", x[2], pos, s, 4, 0, 0)
    elseif x[1] then K.form(x[1], {el = x[2], pos = pos, scale = s, seconds = x[1] == "flames" and 0.9 or nil}) end
    if x[4] then K.burst(x[4], pos, 0.5, dir, 3) end
end

-- ---- every tick
local n = 0
Fx.cost = {ms = 0, worst = 0, ticks = 0}
function Fx.tick()
    local t0 = game.clock()
    n += 1
    K.tick()
    tick_shots(n)
    tick_tells(n)
    for i = #running, 1, -1 do
        local r = running[i]
        local f, act = r[1], r[2]
        if f.act ~= act or f.gone or act.phase == "recovery" then table.remove(running, i)
        elseif n % 2 == 0 then K.burst(r[3] == "dust" and "dust" or "trail_" .. r[3], f.pos, r[3] == "dust" and 0.1 or 0.9, nil, f.player and 2 or 1) end
    end
    tick_auras(n)
    tick_texts(n)
    local ms = game.clock() - t0
    local c = Fx.cost
    c.ms, c.ticks = c.ms + ms, c.ticks + 1
    if ms > c.worst then c.worst = ms end
end
function Fx.stats() local a, b, c = K.count() return {things = a, marks = b, lights = c, skipped = K.stats.skipped, most = K.stats.most, ms = Fx.cost.ms / max(1, Fx.cost.ticks), worst = Fx.cost.worst} end

-- Fight's hooks. It may also call the functions itself: a second call for the same thing does nothing.
function Fx.start()
    local ok, fight = pcall(require, "fight")
    if not ok or F then return end
    F = fight
    local hook = F.on
    hook("start", Fx.begin)
    hook("active", Fx.active)
    hook("hit", Fx.hit)
    hook("block", Fx.block)
    hook("arc", Fx.arc)
    hook("tether", Fx.tether)
    hook("breath", Fx.breath)
    hook("hurt", function(t, k, src)
        if not t.player and not (src and src.player) then return end
        local w = wounds[t]
        if not w then w = {n = 0, by = src, color = "#D9A0FF"} wounds[t] = w end
        if t.player then w.color = "#FF7A68" end
        w.n += k
    end)
    hook("shot", Fx.shot)
    hook("shot_end", Fx.shot_end)
    hook("buff", Fx.buff)
    hook("unbuff", Fx.unbuff)
    hook("stun", Fx.stun)
    hook("heal", Fx.heal)
    hook("interrupted", function(f) uncast(f) K.burst("hit2_arcane", f.pos, 1.2, nil, 2) end)
    hook("finish", function(f) uncast(f) end)
    hook("stun_end", Fx.unstun)
    hook("blast", Fx.blast)
    hook("shot_turn", function(s) K.burst("block", s.pos, 1, nil, 1) end)
    hook("heal_wave", function(_, pos, px) K.ring(pos, 0.3, px * PX, "#7fe08a", 0.7, 5) K.burst("heal", pos, 0.3, nil, 2) end)
    hook("tomb", function(f) K.burst("block", f.pos, 0.8, nil, 3) end)
    hook("wall", Fx.wall)
    hook("wall_end", Fx.wall_end)
    hook("telegraph", function(t) t.fx = Fx.telegraph(t) end)
    hook("telegraph_end", function(t) Fx.untell(t.fx) end)
    hook("ko", function(f) Fx.ko(f) if f.tomb then Fx.tomb(f) end end)
    hook("revive", Fx.revive)
    hook("gone", function(f) uncast(f) Fx.unstun(f) Fx.untomb(f) end)
end
return Fx
