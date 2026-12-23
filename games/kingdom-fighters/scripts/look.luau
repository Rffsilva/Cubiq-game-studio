-- world: none
-- What everybody looks like and how they move. Fight's hooks drive the movement; look_hero knows the
-- people, look_<race> modules know their race and register here:
--   Look.race("goblin", {
--       dress = function(id, unit, variant) ... end,   -- puts rig and parts on; may return a size that replaces the default one
--       clip = function(f, action) return "slam" end,  -- optional; a clip name, nil leaves the choice to look
--       hand = {part = "hand_r", offset = {..}, turn = {..}, scale = 1},   -- optional: how this body holds a weapon
--       own_weapon = {boss_x = true} or true,          -- optional: units whose model already holds one
--   })
-- A clip "swing_1" may have two halves, "swing_1_w" (wind up, holds its last pose) and "swing_1_s" (the blow
-- and after): then the blow falls exactly when the action hits, however long its startup is. A clip without
-- halves starts so that its hit (mod.hits[clip] seconds, 0.3 if not said) meets the action's.
local DB = require("db")
local Look = {}
local H                             -- look_hero
local F                             -- fight, when it is there
local races = {}
local E = {}                        -- entity -> how it stands
local have = {}                     -- rig -> its clips; false when there is no such rig
local LEAD = 4                      -- the blow starts this many ticks60 before the hit

-- Reading a rig's file costs the engine 10 to 60 ms the first time, and all scripts together have 50 in a tick. So a
-- rig that was not read yet is only written down here; rig_reader reads one a tick, on its own account, and Look.read
-- then dresses whoever waits. look_rigs (made by lib/slim.py) says which rigs there are and their clips.
local RIGS = require("look_rigs")
local read, wanted, probe = {}, {}, nil
local function clips_of(name)
    if have[name] == nil then
        local set = {}
        for c in string.gmatch(RIGS[name] or "", "%S+") do set[c] = true end
        have[name] = set
    end
    return have[name]
end
local function rig_on(id, name)
    if have[name] == false then return false end
    if RIGS[name] then
        if read[name] then return (pcall(game.rig, id, name)) end
        if not table.find(wanted, name) then table.insert(wanted, name) end
        return true, true
    end
    local ok = pcall(game.rig, id, name)        -- one of the engine's own
    if not ok then have[name] = false return false end
    if not have[name] then
        -- The engine names the clips of a rig only when asked for one it does not have.
        local set = {}
        local _, err = pcall(game.play, id, "?")
        local list = string.match(tostring(err), "it has: ([^%)]*)")
        for c in string.gmatch(list or "", "[%w_%-]+") do set[c] = true end
        have[name] = set
    end
    return true
end
-- The first of the names that is a rig: the one it got.
function Look.rig(id, ...)
    for _, name in {...} do
        local ok, waits = rig_on(id, name)
        if ok then
            local e = E[id] or {id = id}
            e.rig, e.clips, e.now, e.waits = name, clips_of(name), nil, waits and name or nil
            E[id] = e
            return name
        end
    end
    return nil
end
-- Rigs a place will need: read while the way there is still dark.
function Look.want(...)
    for _, name in {...} do
        if RIGS[name] and not read[name] and not table.find(wanted, name) then table.insert(wanted, name) end
    end
end
function Look.wanted() return wanted[1] end
-- rig_reader's: read the next one, then everybody who waits for it is dressed again.
function Look.read()
    local name = table.remove(wanted, 1)
    if not name then return end
    read[name] = true
    if not probe or not game.entity(probe) then probe = game.spawn{kind = "probe", pos = {x = 0, y = -60, z = 0}} end
    pcall(game.rig, probe, name)
end
local function dress_waiting()
    for id, e in E do
        if e.waits and read[e.waits] and game.time_left() > 12 then
            e.waits = nil
            if not game.entity(id) then E[id] = nil continue end
            pcall(game.rig, id, e.rig)
            e.now = "?"
            if e.again then e.again() elseif H and H.again then H.again(e) end
            if not e.act then Look.rest(id) end
        end
    end
end
function Look.of(id) return E[id] end
function Look.has(id, clip) local e = E[id] return e ~= nil and e.clips ~= nil and e.clips[clip] == true end
-- The engine keeps one set of movement numbers for each figure and every call replaces the last, so the speeds
-- are handed back with the size. Whoever sets a speed later: Look.size(id) is the scale to give along.
function Look.scale(id, s)
    local e = E[id]
    if e then e.scale = s end
    local ok, m = pcall(game.movement, id)
    pcall(game.set_movement, {scale = s, walk = ok and m and m.walk or nil, run = ok and m and m.run or nil}, id)
end
function Look.size(id) return E[id] and E[id].scale or 1 end
-- A model on a part, or nil to take it off. Quiet when either is missing.
function Look.put(id, part, model, how)
    if not model then pcall(game.detach, id, part) return false end
    return (pcall(game.attach, id, part, model, how))
end

-- Weapons -------------------------------------------------------------------------------------------------
function Look.weapon(id, w)
    w = DB.ref(w)
    local e = E[id]
    if not e or not H or not H.weapon then return end
    if e.weapon == w then return end
    e.weapon = w
    H.weapon(id, w, e)
    if not e.act then e.now = nil Look.rest(id) end
end

-- Dressing -------------------------------------------------------------------------------------------------
-- Folk, who come in dozens when a place opens, are dressed a few each tick.
local waiting = {}
function Look.hero(id, char)
    local ok = H and H.hero and H.hero(id, char)
    if not ok then Look.rig(id, "human") end
    local e = E[id]
    if not e then return end
    e.kind = "hero"
    if char and char.gear and char.gear.weapon and H and H.weapon_of then Look.weapon(id, H.weapon_of(char.gear.weapon)) end
end
function Look.npc(id, name) table.insert(waiting, {id = id, name = name}) end
local function npc(id, name)
    local ok = H and H.npc and H.npc(id, name)
    if not ok then
        local cast = DB.json("npc_cast")[name]
        local race = cast and type(cast.race) == "string" and string.match(cast.race, "races/([%w_]+)")
        if race and races[race] then
            Look.foe(id, race, "grunt", name, (cast.size or 100) / 100)
        elseif not Look.rig(id, "npc_" .. name) then
            Look.rig(id, "person_green", "human")
        end
    end
    local e = E[id]
    if e then e.kind = "npc" end
end
function Look.race(name, mod) races[name] = mod end

local BEASTS = {bomb_larva = true}
function Look.foe(id, race, unit, variant, scale)
    unit = unit or "grunt"
    local mod = races[race]
    local size = scale
    if not size then
        local r, u = DB.get("races/" .. tostring(race)), DB.by_id("units", unit)
        size = (r and r.size_percent or 100) * (u and u.size_percent or 100) / 10000
    end
    local own
    if mod and mod.dress then
        local ok, n = pcall(mod.dress, id, unit, variant)
        if ok then own = n else game.log("look " .. race .. "/" .. unit .. ": " .. tostring(n)) end
    end
    if not E[id] or not E[id].rig then
        if race == "human" and H and H.soldier and H.soldier(id, unit, variant) then
        else Look.rig(id, race .. "_" .. unit, race .. "_grunt", BEASTS[unit] and "beast_grey" or "person_dark", "human") end
    end
    local e = E[id]
    if not e then return end
    e.kind, e.race, e.unit, e.mod = "foe", race, unit, mod
    Look.scale(id, type(own) == "number" and own or size)
    e.again = e.waits and function()
        local w = e.weapon
        e.again = nil
        Look.foe(id, race, unit, variant, scale)
        if w then e.weapon = nil Look.weapon(id, w) end
    end or nil
end
function Look.forget(id) E[id] = nil end

-- Movement -------------------------------------------------------------------------------------------------
local function play(e, clip, how)
    if clip and not e.clips[clip] then return false end
    e.now = clip
    return (pcall(game.play, e.id, clip, how))
end
-- Standing and walking are the engine's own; people hold what they carry over it.
function Look.rest(id)
    local e = E[id]
    if not e or not e.rig or e.down then return end
    e.act, e.strike = nil, nil
    local hold = e.hold
    if hold and e.clips[hold] then
        if e.now ~= hold then play(e, hold, {over = "torso", fade = 0.16}) end
    elseif e.now ~= nil then
        e.now = nil
        pcall(game.play, id, nil)
    end
end

local SLOT = {"swing_1", "swing_2", "swing_3"}
local function plain(e, clip) return clip and (e.clips[clip] or e.clips[clip .. "_w"]) and clip or nil end
-- The clip of an action: what the race says, what the person's weapon and Skill say, else the plain one.
local function choose(e, f, act)
    local a = act.a
    if a.kind == 2 then return plain(e, "dodge") or plain(e, "leap") end
    if a.kind == 1 then return plain(e, e.shield and "block_shield") or plain(e, "block") end
    local c
    if e.mod and e.mod.clip then
        local ok, n = pcall(e.mod.clip, f, a)
        c = ok and plain(e, n) or nil
    end
    if not c and H and H.clip then
        local n, base = H.clip(e, a)
        c = plain(e, n) or plain(e, base)
    end
    if c then return c end
    if a.is_special or a.super_cost > 0 then
        if a.reach == 0 or a.projectile then c = plain(e, a.super_cost > 0 and "cast_big" or "cast") end
        c = c or plain(e, a.move_distance > 90 and "leap" or nil)
    elseif e.weapon and e.weapon.ranged and not e.weapon.melee then c = plain(e, "shoot") end
    return c or plain(e, SLOT[a.gatling_slot] or (a.super_cost > 0 and "slam" or "swing_2")) or plain(e, "swing_1")
end

local STATE = {}
function STATE.idle(e) e.down = nil Look.rest(e.id) end
function STATE.hurt(e)
    if e.act or e.down or e.stun then return end
    local t = game.time()
    if (e.flinch or 0) > t then return end
    e.flinch = t + 0.35
    if play(e, "hurt", {over = "torso", once = true, fade = 0.05}) then e.back = t + 0.3 end
end
function STATE.stun(e, ticks60)
    if e.down then return end
    e.act, e.strike = nil, nil
    e.stun = game.time() + (ticks60 or 90) / 60
    play(e, "stun", {fade = 0.1})
end
function STATE.ko(e)
    e.act, e.strike, e.stun, e.back, e.down = nil, nil, nil, nil, true
    play(e, "ko", {fade = 0.08})
end
function STATE.revive(e)
    e.down, e.stun = nil, nil
    if play(e, "rise", {once = true}) then e.back = game.time() + 0.8 else e.now = "?" Look.rest(e.id) end
end
function STATE.roar(e) if play(e, "roar", {once = true}) then e.back = game.time() + 1.2 end end

local function strike(e)
    e.strike = nil
    play(e, e.act_clip .. "_s", e.over and {over = "torso", fade = 0.03} or {fade = 0.03})
end
local PLAIN = {swing_1 = "h1_down", swing_2 = "h1_side", swing_3 = "h1_crush", throw = "h1_throw", shoot = "bow_shot"}   -- on the people's rig
function Look.anim(f, act, ticks60)
    local e = E[type(f) == "table" and (f.body or f.id) or f]
    if not e or not e.rig then return end
    if type(act) == "string" then
        local s = STATE[act]
        if s then s(e, ticks60)
        else                                                                    -- any clip by name, once
            if not e.clips[act] then act = PLAIN[act] or act end
            if not e.clips[act] and e.clips[act .. "_s"] then act ..= "_s" end
            if play(e, act, {once = true}) then e.back = game.time() + 1 end
        end
        return
    end
    if not act or not act.a or e.down then return end
    local a, t = act.a, game.time()
    local clip = choose(e, f, act)
    if not clip then return end
    e.act, e.act_clip, e.stun, e.back, e.strike, e.later = act, clip, nil, nil, nil, nil
    -- Casting on the walk keeps the legs walking.
    e.over = (a.walk_percent > 0 or a.startup >= 24) and a.move_distance == 0 and a.kind == 0
    -- A big beast that stands still for its blow throws its whole body into it.
    if e.mod and e.mod.whole and a.walk_percent == 0 then e.over = false end
    local how = e.over and {over = "torso", fade = 0.08} or {fade = 0.06}
    if e.clips[clip .. "_s"] then
        local lead = math.max(0, a.startup - LEAD) / 60
        if lead <= 0.04 then strike(e) return end
        local slow = clip .. "_w2"                      -- a long wind up of its own, where there is one
        play(e, lead > 0.55 and e.clips[slow] and slow or clip .. "_w", how)
        e.strike = t + lead
    else
        local hits = e.mod and e.mod.hits
        local wait = a.kind == 0 and a.startup / 60 - (hits and hits[clip] or 0.3) or 0
        if wait > 0.05 then e.later = {t + wait, clip, how} else play(e, clip, how) end
    end
end

local function mine(fn) return function(f, ...) local e = f and E[f.body or f.id] if e then fn(e, f, ...) end end end
local function hook()
    F.on("start", mine(function(e, f, act) Look.anim(f, act) end))
    F.on("active", mine(function(e, f, act)
        if e.act ~= act then Look.anim(f, act) end
        if e.strike then strike(e) end
    end))
    local over = mine(function(e, f, act) if e.act == act or not act then e.strike, e.later = nil, nil Look.rest(e.id) end end)
    F.on("finish", over)
    F.on("interrupted", over)
    F.on("hit", function(h) local e = h.target and E[h.target.body or h.target.id] if e and not h.target.dead then STATE.hurt(e) end end)
    F.on("block", function(h) local e = h.target and E[h.target.body or h.target.id]
        if e and play(e, "block_hit", {over = "torso", once = true, fade = 0.03}) then e.back = game.time() + 0.2 e.guard = e.act_clip end end)
    F.on("stun", mine(function(e, f, ticks) STATE.stun(e, type(ticks) == "number" and ticks or f.stun or 90) end))
    F.on("ko", mine(function(e) STATE.ko(e) end))
    F.on("revive", mine(function(e) STATE.revive(e) end))
    F.on("add", mine(function(e, f)
        local own = e.mod and e.mod.own_weapon
        if f.weapon and own ~= true and not (own and own[f.unit]) then Look.weapon(e.id, f.weapon) end
    end))
    F.on("gone", function(f) if f then Look.forget(f.body or f.id) end end)
    if H and H.buff then
        F.on("buff", mine(function(e, f, b) H.buff(e, f, DB.ref(b) or b, true) end))
        F.on("unbuff", mine(function(e, f, b) H.buff(e, f, DB.ref(b) or b, false) end))
    end
end

function Look.start()
    local ok, m = pcall(require, "look_hero")
    if ok then H = m if H.start then H.start(Look) end else game.log("look_hero: " .. tostring(m)) end
    ok, m = pcall(require, "fight")
    if ok and type(m) == "table" and m.on then F = m hook() end
end
local beat = 0
function Look.tick()
    local t = game.time()
    beat += 1
    for _ = 1, math.min(3, #waiting) do
        if game.time_left() < 15 then break end
        local w = table.remove(waiting, 1)
        if game.entity(w.id) then npc(w.id, w.name) end
    end
    dress_waiting()
    for id, e in E do
        if e.scale and e.scale ~= 1 and (beat + id) % 20 == 0 then
            local ok, m = pcall(game.movement, id)
            if ok and m and math.abs((m.scale or 1) - e.scale) > 0.01 then Look.scale(id, e.scale) end
        end
        if e.redo and e.redo < 60 and game.time_left() > 20 then
            local n = e.redo
            H.again(e)
            if e.redo == n then e.redo = nil end
        end
        if e.strike and t >= e.strike then strike(e) end
        if e.later and t >= e.later[1] then local l = e.later e.later = nil play(e, l[2], l[3]) end
        if e.stun and t >= e.stun then e.stun = nil Look.rest(id) end
        if e.back and t >= e.back then
            e.back = nil
            if e.guard and e.act then play(e, e.guard, {fade = 0.08}) elseif not e.act then e.now = "?" Look.rest(id) end
            e.guard = nil
        end
    end
end
function Look.leave(p) E[p] = nil end
return Look
