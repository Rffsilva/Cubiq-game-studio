-- world: none
-- The people: everybody stands on one rig, "hero", and wears the original's pieces on it (look_gear says which
-- and where). An entity carries 16 models at most, so the pieces are asked for in the order they matter.
-- H.clip(e, action) finds the clip for an action from the original's own motion names (look_moves).
local DB = require("db")
local G = require("look_gear")
local MOTION = require("look_moves")
local H = {}
local Look
local MOST = 16
local BIG = 1.06                    -- people stand 1.75 m

-- What is worn ------------------------------------------------------------------------------------------------
local HAIR = {1, 2, 2, 3, 4, 4, 5, 5, 6, 6}                            -- ten hair colours on six
local ORDER = {"head", "hat", "chest", "skirt", "elbow_r", "elbow_l", "knee_r", "knee_l", "foot_r", "foot_l", "shield", "arm_r", "arm_l", "cape", "hair", "beard"}
local SIDES = {arm = true, elbow = true, knee = true, foot = true}
local function piece(want, id, skin)
    for bone, o in G.armor[id] or {} do
        local model = "hr_armor_" .. id .. "_" .. bone .. (o[4] and "_" .. skin or "")
        if SIDES[bone] then
            want[bone .. "_r"], want[bone .. "_l"] = {model, o}, {model, o}
        else want[bone] = {model, o} end
    end
end
local function armor_id(v)
    v = DB.ref(v) or v
    if type(v) == "table" then v = v.id end
    return type(v) == "string" and G.armor[v] and v or nil
end
-- armor = {helm, chest, gloves, pants} (ids, references or items), looks = the choices of the character page
local function dress(e, armor, looks)
    e.armor, e.looks = armor, looks
    local skin, sex = (looks.skin or 2) // 2 + 1, looks.sex or 0
    local want = {}
    piece(want, armor_id(armor.pants) or "bare_pants", skin)
    local skirt = want.skirt
    piece(want, armor_id(armor.chest) or "bare_chest", skin)
    want.skirt = want.skirt or skirt
    piece(want, armor_id(armor.gloves) or "bare_gloves", skin)
    if e.fists then piece(want, e.fists, skin) end
    local helm = e.crown or armor_id(armor.helm)
    if helm then piece(want, helm, skin) end
    local face = sex .. "_" .. (looks.face or 0)
    if G.face[face] then want.head = {"hr_face_" .. face .. "_" .. skin, G.face[face]} end
    local tone, hair = HAIR[(looks.hair_color or 0) + 1] or 1, sex .. "_" .. (looks.hair or 0)
    if G.hair[hair] and not (helm and G.bald[helm]) then want.hair = {"hr_hair_" .. hair .. "_" .. tone, G.hair[hair]} end
    if sex == 0 and G.beard[looks.facial_hair] then want.beard = {"hr_beard_" .. looks.facial_hair .. "_" .. tone, G.beard[looks.facial_hair]} end
    if e.shield_look and G.weapon[e.shield_look] then want.shield = {"w_" .. e.shield_look, G.weapon[e.shield_look]} end
    local room, keep = MOST - (e.in_hand and 1 or 0), {}
    for _, part in ORDER do
        if want[part] and room > 0 then room -= 1 keep[part] = want[part] end
    end
    e.worn = e.worn or {}
    for part in e.worn do
        if not keep[part] then Look.put(e.id, part, nil) e.worn[part] = nil end
    end
    for part, w in keep do
        if e.worn[part] ~= w[1] then
            local o = w[2]
            if Look.put(e.id, part, w[1], {offset = {o[1], o[2], o[3]}}) then e.worn[part] = w[1] else e.redo = (e.redo or 0) + 1 end
        end
    end
end
-- A tick that ran out of time leaves people half dressed; Look.tick comes back to them.
function H.again(e) if e.armor then dress(e, e.armor, e.looks) end if e.weapon and e.in_hand then H.weapon(e.id, e.weapon, e) end end
local function stand(id)
    local e = Look.of(id)
    if e and e.rig == "hero" then return e end
    pcall(game.detach, id)
    if not Look.rig(id, "hero") then return nil end
    e = Look.of(id)
    e.worn, e.in_hand, e.weapon = {}, nil, nil
    return e
end

-- Who has not chosen a face gets the one its class is drawn with.
local FACES = {
    barbarian = {sex = 0, face = 5, hair = 7, hair_color = 5, facial_hair = 7, skin = 2}, wizard = {sex = 0, face = 4, hair = 2, hair_color = 9, facial_hair = 5, skin = 1},
    ranger = {sex = 1, face = 5, hair = 1, hair_color = 3, skin = 4}, cleric = {sex = 1, face = 1, hair = 0, hair_color = 6, skin = 2},
    gladiator = {sex = 0, face = 1, hair = 3, hair_color = 0, facial_hair = 1, skin = 6}, crusader = {sex = 0, face = 0, hair = 0, hair_color = 1, facial_hair = 2, skin = 2},
    druid = {sex = 1, face = 3, hair = 4, hair_color = 4, skin = 4}, assassin = {sex = 1, face = 2, hair = 8, hair_color = 0, skin = 1},
    scholar = {sex = 0, face = 3, hair = 8, hair_color = 8, facial_hair = 9, skin = 8}, monk = {sex = 0, face = 7, hair = 4, facial_hair = 4, hair_color = 0, skin = 3},
}
H.FACES = FACES
local function looks_of(char) return type(char.looks) == "table" and next(char.looks) ~= nil and char.looks or FACES[char.class] or FACES.crusader end
function H.hero(id, char)
    local e = stand(id)
    if not e then return false end
    char = char or {}
    local g = char.gear or {}
    dress(e, {helm = g.helm, chest = g.chest, gloves = g.gloves, pants = g.pants}, looks_of(char))
    Look.scale(id, BIG * (e.grown or 1))
    return true
end
function H.npc(id, name)
    local c = DB.json("npc_cast")[name]
    if not c or c.race then return false end
    local e = stand(id)
    if not e then return false end
    local armor = {}
    for slot, path in c.armor or {} do armor[slot] = string.match(path, "([%w_]+)%.tres$") end
    local tool = type(c.weapon) == "string" and string.match(c.weapon, "([%w_]+)%.tres$")
    if tool and G.weapon[tool] then H.weapon(id, {id = tool}, e) end
    dress(e, armor, c.look or {})
    Look.scale(id, BIG * (c.size or 100) / 100)
    return true
end
-- The Kingdom's own soldiers, one face for each.
function H.soldier(id, unit, variant)
    local e = stand(id)
    if not e then return false end
    local s = G.sets["kingdom_" .. unit] or G.sets["kingdom_" .. tostring(variant)] or G.sets.kingdom_grunt
    local n = type(id) == "number" and id or 0
    dress(e, s, {sex = n // 3 % 2, face = n % 10, hair = n // 2 % 10, hair_color = n // 5 % 10, facial_hair = n % 9, skin = n * 3 % 8})
    return true
end

-- What is held ------------------------------------------------------------------------------------------------
local CHAIN = {penitent_lash = true}
local WAND = {wand = true, last_rite_sceptre = false}
local function class_of(w, how)
    local fam = (w.family or "") ~= "" and w.family or w.id
    if CHAIN[fam] then return "whip" end
    if WAND[fam] then return "wand" end
    if fam == "windreaper" then return "scythe" end
    return how
end
H.class_of = function(w) local g = w and G.weapon[w.id] return g and class_of(w, g[4]) or "fist" end
local HOLD = {one = "hold_one", whip = "hold_one", wand = "hold_one", two = "hold_two", pole = "hold_pole", scythe = "hold_scythe", staff = "hold_staff", bow = "hold_bow", book = "hold_book", fist = "hold_fist"}
local LEFT = {bow = true, book = true, left = true}
function H.weapon(id, w, e)
    local g = w and G.weapon[w.id]
    if e.in_hand then Look.put(id, e.in_hand, nil) e.in_hand = nil end
    e.class = g and class_of(w, g[4]) or "fist"
    e.hold = e.rig == "hero" and HOLD[e.class] or nil
    e.fists = w and not g and G.armor[w.id] and w.id or nil
    e.shield_look = w and w.shield and w.shield_look or nil
    e.shield = e.shield_look ~= nil
    -- The place on the body is kept free before the hand is filled.
    if g then e.in_hand = LEFT[g[4]] and "grip_l" or "grip_r" end
    if e.armor and e.rig == "hero" then dress(e, e.armor, e.looks) end
    if not g then return end
    local hand = e.mod and e.mod.hand
    if e.rig ~= "hero" and not hand then hand = {part = LEFT[g[4]] and "hand_l" or "hand_r"} end
    if hand then
        e.in_hand = hand.part or "hand_r"
        local o = hand.offset or {0, 0, 0}
        local s = hand.scale or 1
        Look.put(id, e.in_hand, "w_" .. w.id, {offset = {g[1] * s + o[1], g[2] * s + o[2], g[3] * s + o[3]}, turn = hand.turn, scale = s})
        if e.shield_look and G.weapon[e.shield_look] and hand.shield then Look.put(id, hand.shield, "w_" .. e.shield_look, {scale = s}) end
    else Look.put(id, e.in_hand, "w_" .. w.id, {offset = {g[1], g[2], g[3]}}) end
end
function H.weapon_of(item)
    if type(item) ~= "table" then return DB.by_id("weapons", item) end
    return DB.by_id("weapons", item.id) or DB.by_id("uniques", item.id) or item
end

-- Forms: the crown of a Super's form and the weapon of its Combo; a wolf's or a bear's head -------------------
local BEAST = {wolf_form = "form_wolf", bear_form = "form_bear"}
local TOP = {}
local function top_of(family)
    if not TOP[family] then
        local best
        for _, path in DB.list("weapons") do
            local w = DB.get(path)
            if type(w) == "table" and w._class == "WeaponData" and (w.id == family or w.family == family) and (not best or (w.tier or 1) > (best.tier or 1)) then best = w end
        end
        TOP[family] = best or false
    end
    return TOP[family] or nil
end
function H.buff(e, f, b, on)
    if e.rig ~= "hero" or type(b) ~= "table" then return end
    local crown = BEAST[b.id] or G.armor["form_" .. tostring(b.id) .. "_crown"] and "form_" .. b.id .. "_crown"
    if not crown then return end
    local moves = DB.ref(b.form_moves)
    local light = moves and tostring(moves.light_attack)
    local family = light and string.match(light, "weapons/([%w_]+)/")
    if on then
        e.crown, e.grown = crown, moves and 1.15 or 1.05
        local w = family and top_of(family)
        if w then e.before = e.before or e.weapon e.weapon = w H.weapon(e.id, w, e) end
    elseif e.crown == crown then
        e.crown, e.grown = nil, nil
        if e.before then e.weapon = e.before e.before = nil H.weapon(e.id, e.weapon, e) end
    else return end
    dress(e, e.armor or {}, e.looks or {})
    Look.scale(e.id, BIG * (e.grown or 1))
    if not e.act then e.now = "?" Look.rest(e.id) end
end

-- Which clip an action is -------------------------------------------------------------------------------------
-- By the original's motion: the clip, then what other weapons do instead.
local swing = {two = "h2_sweep", pole = "pole_sweep", scythe = "reap_sweep", fist = "haymaker", bow = "bow_bash", staff = "pole_sweep"}
local down = {two = "h2_smash", pole = "pole_smash", scythe = "reap_cut", fist = "haymaker", bow = "bow_bash", staff = "staff_plant", book = "tome_raise"}
local point = {two = "h2_shove", pole = "pole_thrust", scythe = "reap_cut", fist = "straight", bow = "bow_bash", staff = "pole_thrust"}
local whirl = {two = "h2_spin", pole = "pole_spin", scythe = "reap_sweep", staff = "pole_spin"}
local rise = {two = "h2_up", pole = "pole_hook", scythe = "reap_leap", fist = "uppercut"}
local spell = {staff = "staff_cast", book = "tome_flick"}
local great = {staff = "staff_raise", book = "tome_raise", bow = "cast_big"}
local M = {
    jab = {"jab"}, hook = {"haymaker"}, haymaker = {"haymaker"}, straight = {"straight"}, uppercut = {"uppercut"}, knee = {"kick"}, headbutt = {"charge"}, sweep = {"spin_kick"}, axe_kick = {"kick"}, spin_kick = {"spin_kick"},
    somersault = {"fly_kick"}, flying_kick = {"fly_kick"}, clap = {"burst"}, slap_flurry = {"barrage"}, barrage = {"barrage"}, inch_punch = {"straight"}, palm_strike = {"push"}, ki_push = {"push"}, ki_wave = {"push"}, cast_push = {"push"},
    chop = {"h1_down", down}, slash_down = {"h1_down", down}, slash_flat = {"h1_side", swing}, axe_hack = {"h1_down", down}, axe_cleave = {"h1_side", swing}, axe_throw = {"h1_throw", {pole = "pole_hurl"}},
    hammer_knock = {"h1_side", swing}, hammer_swing = {"h1_up", rise}, hammer_slam = {"h1_crush", down}, hammer_crush = {"h1_crush", down}, club_bash = {"h1_down", down}, club_swing = {"h1_side", swing},
    mace_strike = {"h1_down", down}, mace_swing = {"h1_side", swing}, smite = {"h1_crush", down}, star_knock = {"h2_shove"}, star_sweep = {"h2_sweep"}, star_smite = {"h2_smash", {one = "h1_crush", pole = "pole_smash", fist = "slam"}},
    maul_shove = {"h2_shove"}, maul_sweep = {"h2_sweep", {pole = "pole_sweep"}}, maul_smash = {"h2_smash"}, blade_slash = {"h2_sweep"}, blade_slash_long = {"h2_sweep"}, blade_thrust = {"h1_thrust", point}, blade_wave = {"h2_up", {one = "h1_up"}},
    kris_stab = {"h1_thrust"}, kris_lunge = {"h1_thrust"}, knife_throw = {"h1_throw"}, knife_hurl = {"h1_throw"}, knife_fan = {"knife_fan"}, knife_flurry = {"stab_flurry", {fist = "barrage"}},
    thrust = {"pole_thrust", {one = "h1_thrust", two = "h2_shove"}}, thrust_high = {"pole_hook"}, spear_lunge = {"pole_thrust", {one = "h1_thrust", two = "h2_shove"}}, halberd_thrust = {"pole_thrust", {two = "h2_shove"}},
    halberd_sweep = {"pole_sweep", {two = "h2_sweep"}}, halberd_hurl = {"pole_hurl", {one = "h1_throw", fist = "h1_throw"}}, halberd_hook = {"pole_hook"}, reap_cut = {"reap_cut"}, reap_sweep = {"reap_sweep"}, reap_leap = {"reap_leap"},
    whip_crack = {"whip_crack"}, whip_overhead = {"h1_down"}, whip_sweep = {"h1_side"}, shield_slam = {"charge"}, shield_jab = {"straight"}, shield_bash = {"haymaker"}, shoulder_charge = {"charge"}, dash = {"charge"}, dash_low = {"charge"},
    lunge = {"h1_thrust", point}, forward = {"push"}, spin = {"spin", whirl}, throw = {"h1_throw", {pole = "pole_hurl", staff = "staff_cast", book = "tome_flick", bow = "cast"}}, grab = {"grab"}, slam = {"slam", {two = "h2_smash", pole = "pole_smash"}},
    slam_side = {"slam"}, sky_hop = {"leap"}, roar = {"roar"}, breathe = {"burst"}, burst = {"burst", {staff = "staff_plant"}}, sky = {"sky", {staff = "staff_raise", book = "tome_raise"}}, beam = {"cast_big", {staff = "staff_cast", book = "tome_flick"}},
    raise = {"cast_big", great}, raise_plant = {"slam", {staff = "staff_plant", pole = "staff_plant"}}, raise_sweep = {"cast_big", great}, pray = {"pray"}, pray_kneel = {"pray"}, cast = {"cast", spell}, cast_sweep = {"push", spell},
    wand_flick = {"cast"}, wand_lash = {"whip_crack"}, focus_pulse = {"push"}, seal_spark = {"cast", spell}, seal_column = {"cast_big", great}, staff_jab = {"staff_cast"}, staff_sweep = {"pole_sweep"}, sceptre_knock = {"pole_sweep"}, sceptre_flash = {"staff_cast"},
    sceptre_orb = {"staff_raise"}, scroll_swat = {"tome_flick"}, verse_unfurl = {"unfurl"}, tome_flick = {"tome_flick"}, page_flick = {"tome_flick"}, tome_cast = {"tome_flick"}, tome_raise = {"tome_raise"}, time_warp = {"tome_raise"},
    bow_shot = {"bow_shot"}, bow_aimed = {"bow_shot"}, bow_power = {"bow_shot"}, bow_sky = {"bow_sky"}, crossbow_shot = {"cast", {bow = "bow_shot"}}, duck_shot = {"cast", {bow = "bow_shot"}}, take_aim = {"cast", {bow = "bow_shot"}}, brand = {"cast"},
}
-- The moves a weapon family shares (enders and Uniques) are named by what they do.
local KIND = {
    breaker = {"h1_crush", down}, rush = {"charge", {two = "h2_shove", pole = "pole_thrust"}}, smite = {"h1_crush", {two = "h2_smash", staff = "staff_plant", whip = "h1_down"}},
    shot = {"h1_throw", {wand = "cast", staff = "staff_cast", bow = "bow_shot", book = "unfurl", pole = "pole_hurl", scythe = "reap_sweep", two = "h2_up", fist = "push"}},
    lunge = {"h1_thrust", point}, nova = {"burst", {two = "h2_spin", pole = "pole_spin", staff = "staff_plant", one = "spin"}}, bolt = {"cast", spell}, hook = {"h1_side", {two = "h2_sweep", pole = "pole_hook", scythe = "reap_cut", staff = "pole_hook", whip = "whip_crack", book = "tome_flick"}},
    impale = {"h1_crush", down}, repel = {"bow_bash", {fist = "push"}}, cleave = {"h1_side", swing}, volley = {"knife_fan", {bow = "bow_sky", pole = "pole_hurl", staff = "staff_raise", book = "unfurl", scythe = "reap_sweep"}},
}
local WHOLE = {one = "h1_crush", whip = "whip_crack", wand = "cast_big", two = "h2_smash", pole = "pole_spin", scythe = "reap_leap", staff = "staff_raise", bow = "bow_sky", book = "unfurl", fist = "barrage"}
local BLOWS = {
    one = {"h1_side", "h1_down", "h1_crush"}, whip = {"whip_crack", "h1_side", "h1_down"}, wand = {"cast", "whip_crack", "cast_big"}, two = {"h2_shove", "h2_sweep", "h2_smash"}, pole = {"pole_thrust", "pole_sweep", "pole_smash"},
    scythe = {"reap_cut", "reap_sweep", "reap_leap"}, staff = {"staff_cast", "pole_sweep", "staff_plant"}, bow = {"bow_shot", "bow_shot", "bow_shot"}, book = {"tome_flick", "tome_flick", "tome_raise"}, fist = {"jab", "haymaker", "push"},
}
function H.motion(a) return MOTION[a.id] end
function H.clip(e, a)
    local c = e.class or "fist"
    local row = BLOWS[c] or BLOWS.one
    local base = row[a.gatling_slot] or row[2]
    local m = MOTION[a.id]
    if not m then return base, base end
    row = M[m] or KIND[string.match(m, "_(%a+)$") or ""]
    if string.sub(m, 1, 7) == "unique_" then return WHOLE[c], base end
    if not row then return base, base end
    return row[2] and row[2][c] or row[1], base
end
function H.start(look) Look = look or Look end
return H
