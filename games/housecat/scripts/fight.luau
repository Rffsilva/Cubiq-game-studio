-- world: none
-- The other fight. To him it is a cat and a wasp. To the cat the room is gone, both of them are drawn by another hand,
-- and it is played like this: the wasp gathers itself and dives, you leap out of the way (Space), it hangs there open for
-- a moment, you strike (click). Three hits, and then the one that counts. C hits at any time but costs food, F slows the wasp.
-- The big moments run as they were filmed for the trailer: reel.luau has the camera and both bodies for every tick.
local U, R = require("util"), require("reel")
local F = { duels = {}, on = nil, home = nil }                               -- `on(p, what)`; `home(p)`: back to the room
F.COST = { flurry = 12, focus = 5, sting = 14 }

local CAT, WASP, CAM = { -1.5, 0, 0, 0 }, { 2.8, 0.45, -0.3, 186 }, { 0.7, 1.35, 5.6, 0.7, 1.45, 0, 62 }
local OPEN = { 1.35, 1.0, -0.12, 200 }                                      -- where it hangs after a miss
local HIT = { 1.97, 1.09, -0.12, 205 }                                      -- where a claw at (0, 0, 0) meets it: measured on the models
local LOOKS = { [0] = "ember", "ink", "ink_white" }
local BACK = { [0] = "fight_ember", "fight_ink", "fight_ink_white" }
local SLOW = 0.35

local function at(d, q) return { x = d.o.x + q[1], y = d.o.y + q[2], z = d.o.z + q[3] } end
local function mix(a, b, u) local q = {} for i = 1, #a do q[i] = a[i] + (b[i] - a[i]) * u end return q end
local function ease(u) u = U.clamp(u, 0, 1) return u * u * (3 - 2 * u) end
local function out(u) u = 1 - U.clamp(u, 0, 1) return 1 - u * u * u end

local function place(d, who, q) d[who .. "_at"] = q game.move(d[who], at(d, q), q[4]) end
local function clip(d, who, name, o) game.play(d[who], name, o or { once = true, fade = 0.04 }) end
local function sound(d, name, v) game.sound_to(d.p, name, v or 1) end
local function camera(d, q, ez) game.set_camera({ view = "third", at = at(d, q), look_at = at(d, { q[4], q[5], q[6] }), fov = q[7], ease = ez or 0 }, d.p) end

-- 0 ember, 1 ink on white, 2 ink turned over. A hard cut, as in a film
local function ink(d, n)
    if d.ink == n then return end
    d.ink = n
    game.set_look(LOOKS[n], { player = d.p })
    if d.back then game.flare_stop(d.back) end
    d.back = game.flare(BACK[n], at(d, n == 0 and { 0.6, 1.3, -1.2 } or { 1.2, 1.4, -1.2 }), { with = d.cast, player = d.p })
end

local function slash(d, q, turn)
    local id = game.spawn { kind = "slash", pos = at(d, q), rig = "slash", model = "slash", yaw = turn or 8 }
    game.set_movement({ scale = q[4] or 1.2 }, id)
    d.cast[#d.cast + 1] = id
    d.gone[#d.gone + 1] = { id, 0.2 }
end

local function go(d, phase) d.phase, d.t, d.done = phase, 0, {} end
local function once(d, key, t) if d.t >= (t or 0) and not d.done[key] then d.done[key] = true return true end return false end

local function reel(d, name, after) go(d, "reel") d.reel, d.name, d.after = R[name], name, after
    local own = name:match("^turn") or name
    if d.reel.cat then clip(d, "cat", own, { once = true, fade = 0 }) end
    if d.reel.wasp then game.set_movement({ scale = d.reel.wasp_scale }, d.wasp) clip(d, "wasp", own, { once = true, fade = 0 }) end
    game[d.reel.cat and "show" or "hide"](d.cat)
    game[d.reel.wasp and "show" or "hide"](d.wasp)
end

local function stance(d)
    game.show(d.cat) game.show(d.wasp)
    game.set_movement({ scale = 1.1 }, d.wasp)
    clip(d, "cat", "stand", { fade = 0.1 }) clip(d, "wasp", "hover", { fade = 0.1 })
    place(d, "cat", CAT)
    d.from = d.wasp_at or WASP
    d.wait = U.between(0.7, 1.7)
    go(d, "hover")
end

function F.start(c, first, hits)
    local p = c.id
    local o = { x = c.pos.x, y = c.pos.y + 45, z = c.pos.z }                -- above the roof: nothing there throws a shadow on them
    local d = { p = p, c = c, o = o, hits = hits or 0, cast = {}, gone = {}, food = c.food }
    d.cat = game.spawn { kind = "duel_cat", name = "you", pos = o, rig = "cat_fight", model = "cat_fight" }
    d.wasp = game.spawn { kind = "duel_wasp", name = "the wasp", pos = at(d, WASP), rig = "wasp_fight", model = "wasp_fight", yaw = 180 }
    d.cast = { d.cat, d.wasp }
    F.duels[p], c.duel = d, d
    game.set_movement({ walk = 0, run = 0, jump = 0 }, p)
    game.ui_set(p, "hud_quiet", true)
    game.loop_to(p, "music", nil, { fade = 0.05 })
    game.loop_to(p, "focus", nil, {})
    game.loop_to(p, "fight", "music_fight", { volume = 0.8, fade = 0.05 })
    game.loop_to(p, "fight_wasp", "wasp_buzz", { volume = 0.3, fade = 0.1 })
    sound(d, "blast", 0.8) sound(d, "roar", 1.2)
    reel(d, "turn_cat", function() sound(d, "wasp_roar", 1.1) reel(d, "turn_wasp", function() stance(d) end) end)
    if not first then d.short = 0.75 end                                      -- seen it before: get on with it
    return d
end

function F.stop(d, how)
    local p = d.p
    F.duels[p], d.c.duel = nil, nil
    game.set_look(nil, { player = p })
    if d.back then game.flare_stop(d.back) end
    if d.aura then game.flare_stop(d.aura) end
    for _, id in d.cast do if game.entity(id) then game.remove(id) end end
    game.loop_to(p, "fight", nil, { fade = 0.25 })
    game.loop_to(p, "fight_wasp", nil, { fade = 0.1 })
    game.set_camera(nil, p)
    game.ui_set(p, "hud_quiet", nil)
    game.ui_set(p, "cue", nil)
    F.on(p, how)
end

-- A blow that lands: the picture turns to ink for a few drawings
local function blow(d, big)
    d.flick = { 2, 2, 1, 2, 0 }
    game.shake(d.p, big and 2.2 or 1.5, 0.35)
    sound(d, "claw", 1.1) sound(d, "blow", 1.2)
    slash(d, { 1.15, -0.25, 0.1, 1.3 })
    game.flare("fight_sparks", at(d, { 1.5, 1.3, 0.1 }), { player = d.p })
end

local function stung(d)
    d.c.health = math.max(0, d.c.health - F.COST.sting)
    clip(d, "cat", "hurt")
    game.shake(d.p, 2, 0.4)
    d.flick = { 1, 2, 1, 0 }
    sound(d, "blow_1", 1.2) sound(d, "hiss", 1)
    F.on(d.p, "stung")
    go(d, "stung")
end

-- What the player presses --------------------------------------------------
function F.press(d, what)
    local ph = d.phase
    if what == "jump" then
        if (ph == "hover" or ph == "threat" or ph == "dive" and d.t < 0.2 or ph == "open") and (d.jumped or 9) > 0.7 then
            d.jumped = 0
            clip(d, "cat", "dodge")
            sound(d, "jump", 0.9)
            game.flare("fight_leap", at(d, d.cat_at or CAT), { player = d.p })
        end
    elseif what == "primary" then
        if ph == "reel" and (d.name == "turn_cat" or d.name == "turn_wasp") and d.t > 0.3 then d.t = 9 return end
        if ph == "open" and (d.jumped or 9) > 0.45 then
            clip(d, "cat", "strike", { once = true, fade = 0 })
            sound(d, "whoosh", 1)
            d.from, d.cat_from = d.wasp_at, d.cat_at
            go(d, "strike")
        elseif ph == "hover" and (d.jumped or 9) > 0.7 and (d.swung or 9) > 0.9 then -- at an open eye: it is gone before the claw is there
            d.swung = 0
            clip(d, "cat", "strike", { once = true, fade = 0 })
            sound(d, "swipe", 1)
            d.wait = math.min(d.wait, d.t + 0.75)
        end
    elseif what == "zoomies" and (ph == "hover" or ph == "open") then
        if d.c.food < F.COST.flurry then return F.on(d.p, "too_hungry") end
        d.c.food = d.c.food - F.COST.flurry
        reel(d, "flurry", function() d.hits = d.hits + 1 d.wasp_at = { 2.4, 0.8, -0.1, 185 } d.next(d) end)
    elseif what == "focus" then
        if d.focus then d.focus = nil sound(d, "focus_out", 0.9)
        elseif d.c.food < 4 then F.on(d.p, "too_hungry")
        else d.focus = true sound(d, "focus_in", 0.9) end
        game.play_speed(d.wasp, d.focus and SLOW or 1)
    end
end

local function finish(d)
    sound(d, "charge", 1.2)
    game.loop_to(d.p, "fight", nil, { fade = 0.1 })
    game.loop_to(d.p, "fight_wasp", nil, { fade = 0.1 })
    reel(d, "breath", function() reel(d, "finish", function() F.stop(d, "won") end) end)
end

local function next_round(d) if d.hits >= 3 then finish(d) else stance(d) end end

local STEP = {}
function STEP.reel(d)
    local r = d.reel
    local n = #r.cam
    local last = d.short and (d.name == "turn_cat" or d.name == "turn_wasp") and d.short or r.seconds
    if d.t >= last then return d.after() end
    local x = d.t * 30 + 1
    local i = math.min(math.floor(x + 0.01), n)
    camera(d, r.cam[i])
    ink(d, r.ink[i])
    if r.cat then place(d, "cat", r.cat[i]) end
    if r.wasp then place(d, "wasp", r.wasp[i]) end
    if d.name == "finish" then
        if once(d, "wind", 0.03) then sound(d, "whoosh_1", 1) end
        if once(d, "hit", 0.26) then sound(d, "blast", 1.6) sound(d, "claw_2", 1.1) sound(d, "blow", 1.2) game.shake(d.p, 3, 0.9) slash(d, { 1.15, -0.25, 0.1, 1.3 }) d.gone[#d.gone][2] = 0.7 end
        if once(d, "away", 0.8) then sound(d, "blast", 1.2) game.flare("fight_sparks", at(d, { 1.9, 1.3, -0.2 }), { player = d.p, scale = 2 }) end
        if once(d, "white", 1.45) then game.ui_set(d.p, "dark", "#FFFFFFFF") end
    elseif d.name == "flurry" then
        for k, b in { 0.10, 0.24, 0.38, 0.52, 0.64, 0.76, 0.86, 0.96 } do
            if once(d, k, b) then
                sound(d, "claw", 0.8) sound(d, k % 2 == 0 and "blow" or "blow_1", 0.7)
                game.shake(d.p, 1.2, 0.2)
                slash(d, { 0.25 + 0.3 * b, k % 2 == 1 and 0.1 or 0.35, k % 2 == 1 and 0.35 or -0.35, 0.95 }, k % 2 == 1 and 8 or 172)
                d.gone[#d.gone][2] = 0.1
            end
        end
    elseif d.name == "turn_cat" and once(d, "shake", 0.25) then game.shake(d.p, 1.5, 0.6)
    elseif d.name == "turn_wasp" and once(d, "shake", 0.3) then game.shake(d.p, 1.2, 0.5) end
end

local function bob(d, q) return { q[1] + math.sin(d.clock * 3) * 0.12, q[2] + math.sin(d.clock * 5.1) * 0.14, q[3], q[4] } end
local function side(d)                                                      -- the picture between the big moments: both of them, whole
    local s = math.sin(d.clock * 0.6) * 0.25
    local mid, wide = 0, 0                                                  -- follows the two of them, and steps back when they are far apart
    if d.cat_at and d.wasp_at then
        mid = U.clamp((d.cat_at[1] + d.wasp_at[1]) / 2 - 0.65, -0.9, 0.9) * 0.7
        wide = math.max(0, d.wasp_at[1] - d.cat_at[1] - 4) * 1.3
    end
    d.cx, d.cw = (d.cx or 0) + (mid - (d.cx or 0)) * 0.2, (d.cw or 0) + (wide - (d.cw or 0)) * 0.25
    camera(d, { CAM[1] + s + d.cx, CAM[2], CAM[3] + d.cw, CAM[4] + d.cx, CAM[5], CAM[6], CAM[7] })
end
local function leap(d)                                                      -- the way of a dodge
    local t = d.jumped or 9
    if t > 0.7 then return CAT end
    local u = t < 0.55 and t / 0.55 or 1
    return { -1.5 - 1.1 * math.sin(math.min(1, t / 0.55) * math.pi * 0.5) + 1.1 * ease((t - 0.5) / 0.2), 1.5 * math.sin(u * math.pi), 0.3 * math.sin(u * math.pi), 0 }
end

function STEP.hover(d)
    side(d)
    place(d, "wasp", mix(d.from, bob(d, WASP), ease(d.t / 0.45)))
    if (d.swung or 9) < 0.95 then
        local u = d.swung
        place(d, "cat", { -1.5 + 1.5 * out(u / 0.2) * (1 - ease((u - 0.55) / 0.35)), 0, 0, 0 })
        local q = d.wasp_at
        place(d, "wasp", { q[1], q[2] + 1.1 * math.sin(math.min(1, u / 0.7) * math.pi), q[3], q[4] })
    else place(d, "cat", leap(d)) end
    if d.t > d.wait and (d.swung or 9) > 0.7 then
        clip(d, "wasp", "threat", { fade = 0.06 })
        if d.focus then game.play_speed(d.wasp, SLOW) end
        game.flare("gleam_eye", d.wasp, { part = "head", player = d.p })
        sound(d, "wasp_roar", 0.45)
        F.on(d.p, "cue_dodge")
        go(d, "threat")
    end
end
function STEP.threat(d)
    side(d)
    place(d, "cat", (d.swung or 9) < 0.95 and d.cat_at or leap(d))
    local q = bob(d, WASP)
    place(d, "wasp", { q[1] + 0.5 * ease(d.t / 0.45) + math.sin(d.clock * 70) * 0.03, q[2] + 0.35 * ease(d.t / 0.45), q[3], q[4] })
    if d.t > 0.6 then
        d.from = d.wasp_at
        clip(d, "wasp", "dive", { once = true, fade = 0.03 })
        if d.focus then game.play_speed(d.wasp, SLOW) end
        sound(d, "whoosh_2", 1)
        go(d, "dive")
    end
end
function STEP.dive(d)
    side(d)
    place(d, "cat", leap(d))
    place(d, "wasp", mix(d.from, { -0.35, 0.75, 0, 180 }, U.clamp(d.t / 0.26, 0, 1) ^ 2))
    if d.t < 0.26 then return end
    if (d.jumped or 9) < 0.55 then                                          -- it hit the place where a cat was
        F.on(d.p, "cue_strike")
        d.from = d.wasp_at
        game.shake(d.p, 0.8, 0.2)
        sound(d, "land", 1)
        clip(d, "wasp", "open", { fade = 0.12 })
        if d.focus then game.play_speed(d.wasp, SLOW) end
        go(d, "open")
    else stung(d) end
end
function STEP.open(d)
    side(d)
    place(d, "cat", leap(d))
    place(d, "wasp", mix(d.from, bob(d, OPEN), out(d.t / 0.3)))
    if d.t > 1.35 then stance(d) end
end
function STEP.strike(d)
    side(d)
    local u = d.t
    place(d, "cat", mix(d.cat_from, { 0, 0, 0, 0 }, u < 0.2 and (u / 0.2) ^ 2 or 1))
    if u > 0.55 then place(d, "cat", mix({ 0, 0, 0, 0 }, CAT, ease((u - 0.55) / 0.35))) local q = d.cat_at place(d, "cat", { q[1], 0.7 * math.sin(U.clamp((u - 0.55) / 0.35, 0, 1) * math.pi), 0, 0 }) end
    if u < 0.2 then place(d, "wasp", mix(d.from, HIT, ease(u / 0.17)))
    elseif u < 0.42 then place(d, "wasp", { HIT[1] + (u - 0.2) * 0.4, HIT[2], HIT[3], HIT[4] })
    else place(d, "wasp", mix({ HIT[1] + 0.09, HIT[2], HIT[3], HIT[4] }, { 3.6, 1.9, -0.8, 225 }, out((u - 0.42) / 0.45))) end
    if once(d, "hit", 0.2) then d.hits = d.hits + 1 clip(d, "wasp", "hurt", { once = true, fade = 0 }) blow(d) F.on(d.p, "hit") end
    if u > 0.95 then next_round(d) end
end
function STEP.stung(d)
    side(d)
    local u = d.t
    place(d, "cat", { -1.5 - 1.3 * out(u / 0.4) * (1 - ease((u - 0.5) / 0.3)), 0.6 * math.sin(U.clamp(u / 0.4, 0, 1) * math.pi), 0, 0 })
    place(d, "wasp", mix(d.wasp_at, WASP, U.clamp(u / 0.8, 0, 1) * 0.25))
    if u > 0.85 then if d.c.health <= 0 then F.stop(d, "lost") else stance(d) end end
end

function F.tick(dt)
    for p, d in F.duels do
        d.next = next_round
        local slow = d.focus and (d.phase == "hover" or d.phase == "threat" or d.phase == "dive" or d.phase == "open") and SLOW or 1
        if d.focus then
            d.c.food = math.max(0, d.c.food - F.COST.focus * dt)
            if d.c.food <= 0 then F.press(d, "focus") F.on(p, "too_hungry") end
        end
        d.t = d.t + dt * slow
        d.clock = (d.clock or 0) + dt * slow
        d.jumped, d.swung = (d.jumped or 9) + dt, (d.swung or 9) + dt
        for i = #d.gone, 1, -1 do
            local g = d.gone[i]
            g[2] = g[2] - dt
            if g[2] <= 0 then table.remove(d.gone, i) local k = table.find(d.cast, g[1]) if k then table.remove(d.cast, k) end game.remove(g[1]) end
        end
        if d.phase ~= "reel" then
            local n = 0
            if d.flick then d.fi = (d.fi or 0) + 1 n = d.flick[math.ceil(d.fi / 2)] if not n then d.flick, d.fi, n = nil, nil, 0 end end
            ink(d, n)
        end
        if game.held(p, "jump") then if not d.space then d.space = true F.press(d, "jump") end else d.space = nil end
        STEP[d.phase](d)
    end
end

return F
