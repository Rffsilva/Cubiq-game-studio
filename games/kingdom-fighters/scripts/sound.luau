-- world: none
-- Sound: effects of the fight, music, the air of each place. The names other parts may call are in sound_cues.luau, the files' real loudness
-- in sound_data.luau (made with the files).
--   Snd.cue(name, where, volume)    where: a position or a fighter (heard around it), a player id (only them), nil (everybody)
--   Snd.music(p, track, fade)       crossfades; nil: silence. Snd.boss_track(unit) -> a boss's own track
--   Snd.place(p, name, music)       a theme, a land, "courtyard", "siege" ...: its air, its small sounds and (unless music == false) its track
--   Snd.ready(p, tracks)            makes music ready before it is needed; call it while the screen is dark
--   Snd.fall(p, land, "boss"|"god") a boss fell: silence, one toll, a sting, then the music comes back
--   Snd.dip(p, seconds)             the music steps back under a heavy blow
--   Snd.source(cue, pos, every_s, volume) -> id, Snd.unsource(id)     a torch, a forge, a frog
--   Snd.tune(p, name, pos)          a tune somebody plays: "camp_goblin".. or "lullaby"; nil ends it
--   Snd.volume(p, kind, value)      "music", "ambience", "menus": 0 to 1 (0.5 as made); without value: what it is
local D = require("sound_data")
local LOOKS = require("sound_looks")
local CUES = require("sound_cues")
local DB = require("db")
local Store = require("store")
local Go = require("go")
local Snd = {CUES = CUES, TRACKS = D.tracks}
local gain = D.gain
local F

-- The ears are the camera's, 13 m from the fighter, where a placed sound keeps 2/13 of itself; PLACED brings it back to about half of full
-- scale, SELF gives a sound without a place the same strength.
local PLACED, SELF = 3.2, 0.45
-- The original's mix at its first settings: music far under the blows, the air of a place felt more than heard.
local MUSIC, AIR = 0.2, 0.09
local FIRST_FADE, FADE, FALL_CUT, FALL_RETURN = 4, 1.5, 0.08, 3.5
local FIGHT_IN, FIGHT_OUT, FIGHT_HOLD = 0.7, 5, 6
local DIP, DIP_IN, DIP_OUT = 0.5, 0.12, 0.7
-- At most this many sounds within WINDOW ticks in one place: 1 the crowd's, 2 those a player is in, 3 warnings, falls and kills.
local WINDOW, CAPS, REPEAT = 8, {9, 16, 24}, 2

-- Layers of a blow by its size: 1 Combo hit, 2 ender or Unique, 3 Special, 4 Super, 5 big Super (the original's impact ladder).
local HIT = {1.13, 0.97, 0.77, 0.57, 0.62}
local BLAST = {0, 0, 0.70, 0.52, 0.56}
local SUPER = {0, 0, 0, 0.57, 0.62}
local BOOM = {0, 0, 0, 0.52, 0.75}
local AFTER = {0, 0, 0.70, 0, 0.62}
local CRY = {0, 0, 0, 0.40, 0}
local KILL = {0, 0.56, 0.56, 0.56, 0.5}
local EFFORT = {0, 0, 0, 0.55, 0.67}
local AFTERMATH = {fire = "aftermath_embers", lightning = "aftermath_embers", ice = "aftermath_shards"}
local FLYING = {arrow = "shot_arrow", knife = "shot_throw", twin_knife = "shot_throw", shuriken = "shot_spin", chakram = "shot_spin", axe = "shot_axe", spear = "shot_spear",
    chain = "shot_chain", vine = "shot_chain", boulder = "shot_boulder", beam = "shot_beam", bolt = "shot_beam", tornado = "shot_tornado", crescent = "shot_crescent",
    ki = "shot_ki", palm = "shot_ki", roar = "shot_roar", missile = "shot_missile"}
local GROUND = {roots = true, fissure = true, stampede = true, crawl_rune = true}
local BODY_SWING = {fist = "fist", palm = "fist", kick = "kick", knee = "kick", crash = "kick"}
local WEAPON_SWING = {fists = "fist", dawnfist_wraps = "fist", penitent_lash = "whip"}
local TIER = {[0] = "l", "m", "h", "h", "h"}
local BUFFS = {holy = "buff_ward", sacred = "buff_ward", nature = "buff_nature", arcane = "buff_arcane", ice = "buff_arcane", lightning = "buff_haste"}
local STATUS = {burning = "status_burn", poisoned = "status_poison", bleeding = "status_bleed", ripping = "status_bleed", slowed = "status_slow", chilled = "status_slow", rooted = "status_root",
    bramble_rooted = "status_root", pinned = "status_root", staggered = "status_stun", stunned = "stunned", challenged = "status_generic", judged = "status_generic", sentenced = "status_generic"}
local VOICES = {human = true, goblin = true, skeleton = true, orc = true, troll = true, demon = true, dragonkin = true}
-- What a room answers to a heavy blow: {ticks later, share}. The engine makes the rest of the echo itself.
local ROOMS = {crypt = {{1, 0.28}, {3, 0.16}}, troll_caverns = {{4, 0.32}, {9, 0.2}, {16, 0.11}}, ember_forge = {{2, 0.25}, {4, 0.14}}, dragons_roost = {{10, 0.18}, {22, 0.08}}, graveyard = {{6, 0.1}}, arena = {{2, 0.25}, {5, 0.16}, {12, 0.09}}}

-- Places that are neither a dungeon's theme nor a land.
local MODES = {castle = "courtyard", home = "courtyard", hall = "hall", survivor = "arena", battle = "siege", duel = "battle", training = "training", tutorial = "training", title = "title"}
local GODS = {goblin = {"boss_skrabba"}, skeleton = {"boss_morwen"}, demon = {"ember_zulvahar"}, orc = {"gorthak_1", "gorthak_2", "gorthak_3", "gorthak_4", "gorthak_5"},
    troll = {"ulgrim_1", "ulgrim_2", "ulgrim_3", "ulgrim_4", "ulgrim_5"}, dragonkin = {"boss_aurelion_1", "boss_aurelion_2", "boss_aurelion_3", "boss_aurelion_4", "boss_aurelion_5"}}
local GOD_OF = {skrabba = "goblin", morwen = "skeleton", zulvahar = "demon", gorthak = "orc", ulgrim = "troll", aurelion = "dragonkin"}
-- Small sounds from somewhere near, by theme: {cue, seconds between, volume}.
local NEAR = {crypt = {{"amb_drip", 8, 0.8}, {"amb_rat", 25, 0.5}}, graveyard = {{"amb_bones", 10, 0.7}, {"amb_crow", 28, 0.6}}, troll_caverns = {{"amb_drip", 7, 0.8}}, ember_forge = {{"amb_ember", 4, 0.8}},
    dragons_roost = {{"amb_wyrm", 25, 0.6}}, scrapmoor = {{"amb_frog", 9, 0.6}}, warcamp = {{"amb_drum", 14, 0.5}}}

local function between(a, b) return a + (b - a) * math.random() end
local tick = 0
local people = {}      -- player -> what they hear
local heard = {}       -- place -> how many sounds in each of the last ticks
local last = {}        -- place and name -> tick
local sources, next_source = {}, 1

local function clamp(v, lo, hi) return v < lo and lo or v > hi and hi or v end
local function race_of(f)
    local r = f.race
    if type(r) == "table" then r = r.id end
    return VOICES[r] and r or "human"
end
-- The player a fighter is, if it is one.
local function player_of(f)
    if not f or not (f.player or f.id) then return nil end
    local p = f.player or f.id
    return people[p] and p or nil
end
local function big(f) return f.boss or (f.radius or 25) > 40 end

-- Room for one more sound in this place now?
local function allowed(place, name, prio)
    local key = place .. "/" .. name
    if tick - (last[key] or -99) < REPEAT then return false end
    local h = heard[place]
    if not h then h = {at = tick, n = 0} heard[place] = h end
    if tick - h.at >= WINDOW then h.at, h.n = tick, 0 end
    if h.n >= CAPS[prio] then return false end
    h.n = h.n + 1
    last[key] = tick
    return true
end
local function around(pos, name, volume, vary)
    local v = volume * (gain[name] or 0) * PLACED
    if vary then v = v * between(0.9, 1.1) end
    if v > 0.02 then game.sound("sfx_" .. name, pos, math.min(v, 4)) end
end
local function emit(f, name, volume, prio, vary)
    if not name or not gain[name] or volume <= 0 or not f.pos then return end
    if f.id and player_of(f) then prio = math.max(prio or 1, 2) end
    if allowed(tostring(f.place), name, prio or 1) then around(f.pos, name, volume, vary) end
end

local function coin(p)
    local me = people[p]
    me.coins = tick - me.coin_at <= 10 and math.min(me.coins + 1, 5) or 0
    me.coin_at = tick
    return ({[0] = "gold_pickup", "gold_pickup_up2", "gold_pickup_up4", "gold_pickup_up7", "gold_pickup_up9", "gold_pickup_up12"})[me.coins]
end
-- On the siege field the shared jingles are its own horns.
local SIEGE = {jingle_fight = "siege_horn", jingle_hard_wave = "siege_wave", jingle_victory = "siege_won", jingle_defeat = "siege_lost"}
local function alone(p, name, volume)
    local me = people[p]
    if not me then return end
    if name == "gold_pickup" then name = coin(p) end
    if Go.place(p) == "battle" then name = SIEGE[name] or name end
    local menu = string.sub(name, 1, 3) == "ui_"
    if name == "ui_move" and (tick - (me.moved or -9) < 3 or tick - (me.pressed or -9) < 4) then return end
    if name == "ui_move" then me.moved = tick elseif menu then
        -- One sound a press: a window's own sound wins over the click that opened it, a click never follows it.
        if (name == "ui_select" or name == "ui_back") and tick - (me.pressed or -9) < 2 then return end
        me.pressed = tick
    end
    if tick - (me.last[name] or -9) < REPEAT then return end
    me.last[name] = tick
    game.sound_to(p, "sfx_" .. name, math.min(volume * gain[name] * SELF * (me.set.menus * 2) ^ 2, 4))
    -- A jingle has the stage.
    if string.sub(name, 1, 7) == "jingle_" or string.sub(name, 1, 6) == "sting_" then Snd.dip(p, 1.2) end
end
function Snd.cue(name, where, volume)
    local c = CUES[name] or string.sub(name, 1, 6) == "plate_" and CUES.plate or string.sub(name, 1, 7) == "strike_" and not gain[name] and CUES.strike_slam
    local file, v = c and c[1] or name, (c and c[2] or 1) * (volume or 1)
    if not gain[file] then return false end
    if type(where) == "number" then
        if people[where] then alone(where, file, v) return true end
        local e = game.entity(where)
        if not e then return false end
        where = e.pos
    elseif type(where) == "table" and where.pos then
        emit(where, file, v, 3)
        return true
    end
    if where == nil then for p in people do alone(p, file, v) end return true end
    if allowed(math.floor(where.x / 60) .. "," .. math.floor(where.z / 60), file, 3) then around(where, file, v) end
    return true
end

-- Which sound an action makes (the original's SoundMap): from its element, its shape, its weight and what it does.
local function element(a) return LOOKS.elements[a.id] or "blunt" end
local function rung(a)
    if a.is_gauge_move or (a.super_cost or 0) > 0 then return ((a.super_cost or 0) >= 2 or ((a.super_cost or 0) <= 0 and a.poise >= 4)) and 5 or 4 end
    if a.is_special then return 3 end
    local slot = a.gatling_slot or 0
    if slot == 3 or string.find(a.id, "_ender_", 1, true) or string.find(a.id, "_unique", 1, true) or (slot == 0 and (a.poise or 0) >= 2) then return 2 end
    return 1
end
Snd.rung = rung
local start_of = {}
local function start_sound(a)
    if start_of[a] ~= nil then return start_of[a] end
    local el, name = element(a), nil
    local shot = DB.ref(a.projectile)
    if a.kind == 1 then name = "guard_raise"
    elseif a.kind == 2 then name = "dodge"
    elseif shot then
        local shape = LOOKS.projectile_shapes[a.id] or ((shot.speed or 0) > 0 and "orb" or "pillar")
        name = (shot.speed or 0) == 0 and "strike_" .. shape or GROUND[shape] and "ground_" .. shape or FLYING[shape] or "cast_" .. el
    elseif (a.area_radius or 0) > 0 then name = "area_" .. (LOOKS.area_shapes[a.id] or "shockwave")
    elseif a.no_hitbox then
        if (a.heal or 0) > 0 then name = "heal"
        elseif (a.move_distance or 0) ~= 0 then name = el == "arcane" and "blink" or "dash"
        else name = BUFFS[el] or "buff_power" end
    else
        local weapon = string.gsub(string.gsub(string.gsub(string.gsub(a.id, "_light$", ""), "_medium$", ""), "_heavy$", ""), "_ender_.*$", "")
        name = "swing_" .. (WEAPON_SWING[weapon] or BODY_SWING[LOOKS.melee_shapes[a.id]] or el) .. "_" .. (TIER[a.poise] or "l")
    end
    -- A shape nobody recorded sounds like its element.
    if not gain[name] then name = shot and "cast_" .. el or "swing_blunt_" .. (TIER[a.poise] or "l") end
    start_of[a] = name
    return name
end
Snd.start_sound = start_sound

-- Hooks of the fight. An act may come as the running action {a = ActionData} or as the ActionData itself.
local function data(act) return act and (act.a or act) end
local function mark(f)
    local s = f.snd
    if not s then s = {} f.snd = s end
    return s
end
local on = {}
function on.start(f, act)
    local a = data(act)
    if not a then return end
    local r, start = rung(a), a.startup or 1
    if a.kind ~= 0 then emit(f, start_sound(a), a.kind == 2 and 0.9 or 0.6, 1) return end
    if (a.super_cost or 0) > 0 then
        -- A breath in that must end where the blow begins: later for a slow one, its last moment for a quick one.
        local name = r == 5 and "ultimate_start" or "super_start"
        local room, length = (start - 2) / 60, r == 5 and 0.77 or 0.479
        if room >= length then
            local id = f.id
            game.after(room - length, function() if f.act and data(f.act) == a and f.id == id then emit(f, name, 1, 3) end end)
        elseif room >= 0.12 then emit(f, name .. "_short", 1, 3) end
    end
    if a.telegraphed and start >= 14 then
        local name = start >= 60 and "windup_l" or start >= 36 and "windup_m" or "windup_s"
        emit(f, name, 1.1, 3)
        if start >= 36 and f.boss and F then for _, o in F.all(f.place) or {} do local p = player_of(o) if p then Snd.dip(p, start / 60) end end end
    end
end
function on.cast(f) emit(f, "cast_start", 0.6, 1) end
function on.active(f, act)
    local a = data(act)
    if not a or a.kind ~= 0 then return end
    local name, r = start_sound(a), rung(a)
    if a.cast_shape == 1 then emit(f, "cast_release", 0.6, 1) end
    emit(f, name, string.sub(name, 1, 6) == "swing_" and 0.7 or 1, r >= 3 and 2 or 1, true)
    if r >= 4 then
        local v = "effort_" .. race_of(f)
        emit(f, v, EFFORT[r] * (big(f) and 1.2 or 1), 2)
    end
end
function on.interrupted(f) emit(f, "interrupted", 0.6, 2) end
local function engage(p, foe)
    local me = people[p]
    if not me then return end
    me.fight_at = tick
    if foe and foe.boss and not foe.snd.sung and not me.sting then
        foe.snd.sung = true
        local track = Snd.boss_track(foe.unit)
        -- A god's later phases and modules that chose a track themselves keep it.
        if track and not (me.track and (string.sub(me.track, 1, 5) == "boss_" or string.find(me.track, "^ember_[^f]") or string.find(me.track, "^gorthak") or string.find(me.track, "^ulgrim") or me.track == "boss")) then
            for _, o in F.all(foe.place) or {} do local q = player_of(o) if q then Snd.music(q, track) end end
        end
    end
end
function on.hit(h)
    local t, src = h.target, h.src
    local a = data(h.a)
    if not t or not t.pos or not a then return end
    local s, r, el = mark(t), rung(a), element(a)
    local prio = (player_of(src) or player_of(t)) and 2 or 1
    local name = "hit_" .. el .. "_" .. (r > 1 and "h" or TIER[h.level or a.poise] or "l")
    emit(t, name, HIT[r], prio, true)
    s.rung, s.at = r, tick
    if r >= 3 then
        -- A Skill that hits ten times blasts once, and a crowd hears two blasts at a time.
        local by = src and mark(src) or s
        local serial = h.act and h.act.serial or a
        if by.blasted ~= serial or tick - (by.blast_at or -99) > 20 then
            by.blasted, by.blast_at = serial, tick
            emit(t, "blast_" .. el, BLAST[r], prio)
            emit(t, "hit_super", SUPER[r], prio)
            emit(t, "blast_boom", BOOM[r], prio)
            emit(t, "pain_" .. race_of(t), CRY[r], prio)
            emit(t, AFTERMATH[el] or "aftermath_debris", AFTER[r], 1)
            local room = ROOMS[t.place_theme or (people[player_of(src) or player_of(t)] or {}).room]
            if room and gain[name] then
                local pos = {x = t.pos.x, y = t.pos.y, z = t.pos.z}
                if allowed(tostring(t.place), "echo", 1) then for _, e in room do game.after(e[1] / 30, function() around(pos, name, HIT[r] * e[2]) end) end end
            end
            if r == 5 then for _, p in {player_of(src), player_of(t)} do Snd.dip(p, 0.35) end end
        end
    end
    local damage = h.damage or 0
    if (h.barrier or 0) > 0 then emit(t, (t.barrier or 0) <= 0 and "barrier_break" or "barrier_hit", 1.3, prio)
    elseif damage > 0 and (t.defense or 0) > 0 then emit(t, "armor_clang", 0.7, 1) end
    local p, q = player_of(t), player_of(src)
    if p then
        engage(p, src and src.boss and mark(src) and src)
        local share = 100 * damage / math.max(t.max_hp or 1, 1)
        if share >= 2 then alone(p, "hit_taken", 1.1 * clamp(share / 25, 0.35, 1)) end
    end
    if q then engage(q, t.boss and t) end
end
function on.block(h)
    local t, a = h.target, data(h.target.act)
    local look = a and LOOKS.defense_shapes[a.id] or "plain"
    local p = player_of(t)
    -- A Block raised at the last moment rings: a note of the music playing, a step higher with each one in a row.
    if p and a and t.act.t - a.startup <= 4 then
        local me = people[p]
        emit(t, gain["parry_ok_" .. look] and "parry_ok_" .. look or "parry_ok_plain", 1, 3)
        me.parries = tick - (me.parry_at or -999) < 150 and math.min(me.parries + 1, 8) or 1
        me.parry_at = tick
        local k = D.tracks[me.track] or D.tracks.title
        local scale = k.scale or {0, 2, 3, 5, 7, 8, 10}
        alone(p, "parry_tone_n" .. ((((k.tonic or 2) - 51) % 12) + scale[(me.parries - 1) % #scale + 1]) % 12, 0.9)
    else emit(t, look == "holy" and "block_holy" or "block_ok", 1, 2) end
    if p then people[p].fight_at = tick end
end
function on.guard_broken(t) emit(t, "barrier_break", 1, 3) end
function on.evade(t) emit(t, "evade", 0.8, 2) end
function on.crash(f) emit(f, "hit_blunt_h", 0.8, 2) end
function on.summon(f) emit(f, "area_roar", 0.8, 2) end
function on.tomb(t, by, left) if left > 0 then emit(t, "tombstone_hit", 0.9, 3, true) end end
function on.heal_wave(src, pos) emit({place = src.place, pos = pos}, "area_holy_light", 0.55, 1) end
-- What bleeds and burns ticks; what lies on the floor bites.
function on.hurt(t, n, src, opts)
    local s = mark(t)
    if opts.kind == "dot" then if tick - (s.dot or -99) >= 12 then s.dot = tick emit(t, "dot_tick", 1, 1) end
    elseif opts.kind == "hazard" or opts.kind == "floor" then if tick - (s.floor or -99) >= 12 then s.floor = tick emit(t, "strike_thorns", 0.7, 2) end end
    local p = player_of(t)
    if p and opts.kind ~= "dot" and n * 50 >= t.max_hp then alone(p, "hit_taken", 0.6) end
end
-- A boss's or god's mark on the ground is heard before the blow.
local WARN = {slam = {"windup_l", 1}, sweep = {"windup_m", 1}, clap = {"windup_m", 1}, hunt = {"windup_s", 0.9}, hand = {"windup_m", 0.9}, rain = {"windup_s", 0.7}, pike = {"windup_s", 0.8}, boulder = {"cue_timber", 0.9},
    quake = {"cue_earth", 1}, fall = {"cue_earth", 0.9}, bolt = {"windup_s", 0.9}, meteor = {"cue_flame", 0.9}, geyser = {"cue_flame", 0.7}}
function on.telegraph(t)
    local w = type(t.look) == "string" and WARN[t.look]
    if w and t.shape and t.shape.pos then emit({place = t.place, pos = t.shape.pos}, w[1], w[2], 3) end
end
function on.stun(f) emit(f, "stagger", 1.3, 2) end
function on.ko(f, killer)
    if not f.pos then return end
    local s, race = mark(f), race_of(f)
    if s.at and tick - s.at <= 1 and s.rung >= 2 then emit(f, race == "skeleton" and "kill_bone" or "kill_flesh", KILL[s.rung], 2) end
    if f.rank == 3 or f.boss or player_of(f) then emit(f, "ko", 1, 3) else emit(f, "ko", 0.7, 1) end
    emit(f, big(f) and gain["death_" .. race .. "_big"] and "death_" .. race .. "_big" or "death_" .. race, 1, f.boss and 3 or 2)
    if f.tomb then emit(f, "tombstone_fall", 0.9, 3) end
    if not f.boss then return end
    for _, o in F.all(f.place) or {} do if o ~= f and o.boss and not o.dead then return end end
    local god = GOD_OF[string.match(f.unit or "", "_(.+)$") or f.unit]
    for _, o in F.all(f.place) or {} do local p = player_of(o) if p then Snd.fall(p, race, god and "god" or "boss") end end
end
function on.revive(f) emit(f, f.player and "tombstone_revive" or "bones_rise", 0.9, 3) end
function on.heal(t, n, src, h)
    local s = mark(t)
    if tick - (s.healed or -99) < 15 then return end
    s.healed = tick
    if src and src ~= t then emit(t, "heal", 0.45, 1)
    else
        -- A heal that is the whole action sounded as it came out.
        if not (h and h.a) and (n or 0) * 50 >= (t.max_hp or 0) then emit(t, "heal", 0.6, 1) end
    end
end
function on.buff(t, b, src)
    local name = STATUS[b.id] or ((b.dot_damage or 0) > 0 and "status_poison") or (b.rooted and "status_root") or (src and src ~= t and F.hostile and F.hostile(src, t) and "status_generic")
    if name then emit(t, name, 0.8, 1) end
end
-- An action's own shot sounded with the action; one sent by something else (a trap, a hail, a boss's lying fire) speaks for itself.
function on.shot(s)
    if s.act or s.child or s.echo then return end
    emit({place = s.place, pos = s.pos}, start_sound(s.a), 0.5, 1, true)
end
function on.shot_end(s, why) if why == "wall" then emit({place = s.place, pos = s.pos}, "hit_" .. element(s.a) .. "_l", 0.5, 1, true) end end

-- Music. Slots of each player: music, fight (the same track's war drums, in step, heard while blows fall), air, tune, and ready_n.
local function level(me, kind) return (kind == "music" and MUSIC or AIR) * (me.set[kind] * 2) ^ 2 end
local function play(p, fade)
    local me = people[p]
    local t = D.tracks[me.track]
    local v = level(me, "music") * (me.dipped and DIP or 1)
    if not t or me.sting then
        game.loop_to(p, "music", nil, {fade = fade})
        game.loop_to(p, "fight", nil, {fade = fade})
        return
    end
    me.known["mus_" .. me.track] = true
    game.loop_to(p, "music", "mus_" .. me.track, {volume = v, fade = fade})
    if t.fight then game.loop_to(p, "fight", "mus_" .. me.track .. "_fight", {volume = me.fighting and v * t.fight or 0, fade = fade})
    else game.loop_to(p, "fight", nil, {fade = fade}) end
end
function Snd.music(p, track, fade)
    local me = people[p]
    if not me then return false end
    if track then
        -- A place's or a land's name will do.
        local land = not D.tracks[track] and DB.get("world/regions/" .. track)
        track = land and land.music or track == "battle" and Go.place(p) == "battle" and "siege" or D.tracks[track] and track or MODES[track] or "boss_" .. track
        if not D.tracks[track] then return false end
    end
    me.asked = tick
    if me.track == track then return true end
    local first = not me.played
    me.track, me.played, me.fighting = track, true, false
    play(p, fade or first and FIRST_FADE or FADE)
    return true
end
function Snd.playing(p) return people[p] and people[p].track end
function Snd.boss_track(unit)
    if not unit then return nil end
    local short = string.match(unit, "^%a+_(.+)$") or unit
    local god = GOD_OF[short]
    if god then return GODS[god][1] end
    for _, name in {"boss_" .. unit, "boss_" .. short, "ember_" .. short} do if D.tracks[name] then return name end end
    return "boss"
end
function Snd.dip(p, seconds)
    local me = p and people[p]
    if not me then return end
    me.dip_until = math.max(me.dip_until or 0, tick + math.ceil(seconds * 30))
    if not me.dipped then me.dipped = true play(p, DIP_IN) end
end
function Snd.ready(p, tracks)
    local me = people[p]
    if not me then return end
    for _, t in tracks do
        local name = D.tracks[t] and "mus_" .. t or D.tunes[t] and "mus_" .. t
        if name and not me.known[name] and me.readying < 20 then
            me.known[name] = true
            me.readying = me.readying + 1
            game.loop_to(p, "ready_" .. me.readying, name, {volume = 0, fade = 0})
            me.ready_until = tick + 45
        end
    end
end
function Snd.fall(p, land, kind)
    local me = people[p]
    land = GOD_OF[land] or land
    local name = (kind == "god" and "fall_god_" or "fall_") .. tostring(land)
    if not me or not D.tunes[name] then return false end
    me.sting = tick + math.floor((D.tunes[name] - 0.15) * 30)
    -- The boss's own track does not come back.
    if me.home then me.track = me.home end
    me.fighting = false
    play(p, FALL_CUT)
    game.loop_to(p, "sting", "mus_" .. name, {volume = level(me, "music") * 1.4, fade = 0})
    return true
end
function Snd.tune(p, name, pos)
    local me = people[p]
    if not me then return end
    if not D.tunes[name or ""] then game.loop_to(p, "tune", nil, {fade = 0.3}) return end
    game.loop_to(p, "tune", "mus_" .. name, {volume = math.min(4, level(me, "music") * 9), fade = 0.5, at = pos})
end

local function land_god(land) return (string.gsub(string.match(land.god, "([%w_]+)$"), "_", "")) end
local function air(p, fade)
    local me = people[p]
    if D.beds[me.bed or ""] then game.loop_to(p, "air", "amb_" .. me.bed, {volume = level(me, "ambience"), fade = fade})
    else game.loop_to(p, "air", nil, {fade = fade}) end
end
function Snd.place(p, name, music)
    local me = people[p]
    if not me then return end
    name = name or "title"
    local land = DB.get("world/regions/" .. name)
    local theme = land and land.theme or MODES[name] or name
    local god = land and land.god and GOD_OF[land_god(land)]
    me.placed, me.where = tick, name
    me.bed = D.beds[name] and name or D.beds[theme] and theme or nil
    me.near, me.room = NEAR[theme], god and "arena" or theme
    me.near_at = {}
    air(p, FADE)
    if music == false then return end
    local track = type(music) == "string" and music or land and D.tracks[land.music] and land.music or D.tracks[theme] and theme
    if track then me.home = track Snd.music(p, track) end
end
-- Somebody arrived: the place's air and music, unless its own part chose them, and what it will need, made ready while it is still dark.
local function arrived(p, name, opts)
    local me = people[p]
    local where = opts.theme or opts.region or opts.land or opts.dungeon
    if type(where) == "table" then where = where.id or where.theme end
    where = type(where) == "string" and string.match(where, "([%w_]+)$") or name
    if tick - me.placed <= 60 then where = me.where else Snd.place(p, where, tick - me.asked <= 60 and me.track or nil) end
    local land, list = DB.get("world/regions/" .. where), {}
    local theme = land and land.theme or where
    local voice = D.tracks[theme] and D.tracks[theme].land
    if land and land.god then
        for _, t in GODS[GOD_OF[land_god(land)]] do table.insert(list, t) end
        table.insert(list, "fall_god_" .. voice)
    elseif land or name == "dungeon" then
        local d = not land and DB.get("dungeons/themes/" .. theme)
        for _, unit in land and land.boss_camps or d and d.bosses or {} do table.insert(list, Snd.boss_track(unit)) end
        table.insert(list, "fall_" .. tostring(voice))
    end
    Snd.ready(p, list)
end

function Snd.source(cue, pos, every, volume)
    local id = next_source
    next_source = id + 1
    local c = CUES[cue]
    sources[id] = {name = c and c[1] or cue, pos = pos, every = every or 8, volume = volume or 1, at = tick + math.floor(between(0, (every or 8) * 30))}
    return id
end
function Snd.unsource(id) sources[id] = nil end

function Snd.volume(p, kind, value)
    local me = people[p]
    if not me then return 0.5 end
    if value then
        me.set[kind] = clamp(value, 0, 1)
        Store.save(p, "sound", me.set)
        if kind == "music" then play(p, 0.2) elseif kind == "ambience" then air(p, 0.2) end
    end
    return me.set[kind]
end

function Snd.start()
    local ok, f = pcall(require, "fight")
    if ok and type(f) == "table" and f.on then
        F = f
        for name, fn in on do
            F.on(name, function(...)
                local good, err = pcall(fn, ...)
                if not good then game.log("sound." .. name .. ": " .. tostring(err)) end
            end)
        end
    end
end
Snd.hooks = on
function Snd.join(p)
    local set = Store.load(p, "sound") or {}
    people[p] = {set = {music = set.music or 0.5, ambience = set.ambience or 0.5, menus = set.menus or 0.5}, last = {}, coins = 0, coin_at = -99, placed = -99, asked = -99, known = {}, readying = 0, fight_at = -999, near_at = {}}
    if not Go.place(p) then Snd.music(p, "title") end
end
function Snd.leave(p) people[p] = nil end

function Snd.tick()
    tick = tick + 1
    for p, me in people do
        if me.sting and tick >= me.sting then
            me.sting = nil
            game.loop_to(p, "sting", nil, {fade = 0.1})
            play(p, FALL_RETURN)
        end
        if me.dipped and tick >= me.dip_until then me.dipped = false play(p, DIP_OUT) end
        local fighting = tick - me.fight_at < FIGHT_HOLD * 30
        if fighting ~= me.fighting then me.fighting = fighting play(p, fighting and FIGHT_IN or FIGHT_OUT) end
        if me.ready_until and tick >= me.ready_until then
            for i = 1, me.readying do game.end_loop("ready_" .. i, p) end
            me.readying, me.ready_until = 0, nil
        end
        if tick % 10 == 0 then
            local name, opts = Go.place(p)
            if opts ~= me.at then me.at = opts if name then arrived(p, name, opts) end end
            for i, n in me.near or {} do
                local at = me.near_at[i]
                if at and tick >= at then
                    local e = game.entity(p)
                    if e then local w = between(0, 6.28) around({x = e.pos.x + math.cos(w) * 7, y = e.pos.y + 1, z = e.pos.z + math.sin(w) * 7}, n[1], n[3] * 0.6) end
                end
                if not at or tick >= at then me.near_at[i] = tick + math.floor(n[2] * 30 * between(0.5, 1.5)) end
            end
        end
    end
    if tick % 6 == 0 then
        local ears
        for id, s in sources do
            if tick >= s.at then
                s.at = tick + math.floor(s.every * 30 * between(0.5, 1.5))
                if not ears then ears = {} for p in people do local e = game.entity(p) if e then table.insert(ears, e.pos) end end end
                for _, e in ears do
                    local dx, dz = e.x - s.pos.x, e.z - s.pos.z
                    if dx * dx + dz * dz < 256 then around(s.pos, s.name, s.volume * 0.7) break end
                end
            end
        end
        if tick % 1800 == 0 then table.clear(last) table.clear(heard) end
    end
end
return Snd
