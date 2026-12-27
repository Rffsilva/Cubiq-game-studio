-- What the sixty-five class skills do, and the bar that shows them.
-- world: none
--
-- A spell is fn(c) with c = { p, e, pos, aim, eye, me }: it returns nothing
-- when it worked, or a few words saying why not (then it costs nothing).

local sound = require("sound")
local kit = require("kit/core")
local health = require("kit/health")
local classes = require("classes")
local C = require("combat")
local moves = require("moves")
local aiming = require("aim")
local flair = require("flair")
local city = require("city")

local M = {}
local S = {}

local at, ring, beam = C.at, C.ring, C.beam

local function play(name, pos, volume)
    sound.at(name, pos, volume or 0.2)
end

local function aimed(c, range)
    local id, e = C.target(c.p, c.aim, c.eye, range)
    if not id then
        return nil, nil, "Look at a foe" .. (if range > 6 then " within " .. range .. " m" else " close by")
    end
    return id, e
end

-- From the hand, not from between the eyes.
local function hand(c)
    return { x = c.eye.x + c.aim.x * 0.7 - c.aim.z * 0.25, y = c.eye.y + c.aim.y * 0.7 - 0.25, z = c.eye.z + c.aim.z * 0.7 + c.aim.x * 0.25 }
end

-- A bolt from the hand to where the crosshair points.
local function bolt(c, spec, on_hit)
    local from = hand(c)
    local id, e = C.target(c.p, c.aim, c.eye, 40)
    local to
    if id then
        local t = kit.dist(e.pos, from) / (spec.speed or 30)
        to = { x = e.pos.x, y = e.pos.y + 0.8 + 0.5 * (spec.gravity or 0) * t * t, z = e.pos.z }
    else
        to = { x = c.eye.x + c.aim.x * 40, y = c.eye.y + c.aim.y * 40, z = c.eye.z + c.aim.z * 40 }
    end
    spec.from, spec.dir = from, { x = to.x - from.x, y = to.y - from.y, z = to.z - from.z }
    return C.shoot(c.p, spec, on_hit)
end

local function pet(c, props, rig, name, seconds)
    local m = c.me
    if m.pet and game.entity(m.pet) then
        game.remove(m.pet)
    end
    local spot = C.beyond(c.pos, { x = -c.aim.z, y = 0, z = c.aim.x }, 2) or c.pos
    props.owner, props.ends, props.summoned = c.p, game.time() + seconds, true
    props.damage *= C.power(c.p)
    game.effect("poof", spot)
    m.pet = game.spawn({ kind = "companion", name = name, pos = spot, rig = rig, script = "companion", props = props })
    if rig == "skeleton" then
        require("foes").arm(m.pet, "sword")
    end
end

---------------------------------------------------------------- warrior

S.warrior = {
    function(c)
        local id, _, no = aimed(c, 4.2)
        if not id then
            return no
        end
        play("sk_warrior_1", c.pos, 0.23)
        C.dot(c.p, id, "rend", 18, 6, "blood_hit")
        C.hurt(c.p, id, 34, "blood_burst")
    end,
    function(c)
        local id, e, no = aimed(c, 22)
        if not id then
            return no
        end
        local d = kit.dist(e.pos, c.pos)
        local dir = { x = e.pos.x - c.pos.x, y = 0, z = e.pos.z - c.pos.z }
        play("sk_warrior_2", c.pos, 0.32)
        C.dash(c.p, dir, 24, math.min(1.2, d / 22), function(pos)
            local f = game.entity(id)
            game.effect("steel_hit", pos)
            return f ~= nil and kit.dist(f.pos, pos) > 2
        end, function(pos)
            local f = game.entity(id)
            if f and kit.dist(f.pos, pos) < 4 then
                play("thump", pos, 0.3)
                C.stun(id, 2)
                C.hurt(c.p, id, 14, "steel_burst")
                M.gain(c.p, 25)
            end
        end)
    end,
    function(c)
        C.channel(c.p, 3, 0.32, function(e)
            play("sk_warrior_3", e.pos, 0.29)
            game.swing(c.p)
            ring("steel_hit", { x = e.pos.x, y = e.pos.y + 0.9, z = e.pos.z }, 2.6, 12)
            for _, id in C.around(e.pos, 4) do
                C.hurt(c.p, id, 17, "steel_hit")
            end
        end)
    end,
    function(c)
        play("sk_warrior_4", c.pos, 0.20)
        ring("steel_hit", c.pos, 1, 8)
        C.buff(c.p, "stance", 6, { label = "Iron Stance", cut = 0.6 })
    end,
    function(c)
        local id, _, no = aimed(c, 4.2)
        if not id then
            return no
        end
        local hurt = 1 - health.get(id) / health.max(id)
        play("sk_warrior_5", c.pos, 0.32)
        C.hurt(c.p, id, 30 * (1 + 2 * hurt), "blood_burst")
    end,
}

---------------------------------------------------------------- paladin

S.paladin = {
    function(c)
        local id, e, no = aimed(c, 4)
        if not id then
            return no
        end
        play("sk_paladin_1", c.pos, 0.20)
        flair.effect("holy_burst", at(e))
        C.hurt(c.p, id, 32)
        C.heal(c.p, 11, "holy_aura")
    end,
    function(c)
        play("throw", c.pos, 0.25)
        bolt(c, { speed = 26, model = "p_hammer", trail = "holy_hit", fx = "holy_burst", life = 1.5 }, function(id, pos)
            play("sk_paladin_2", pos, 0.20)
            if id then
                C.stun(id, 3, "holy_hit")
                C.hurt(c.p, id, 20)
            end
        end)
    end,
    function(c)
        local pos = c.pos
        play("sk_paladin_3", pos, 0.23)
        C.zone({ pos = pos, radius = 5, seconds = 8, every = 1, fx = "holy_hit", tick = function()
            for _, id in C.around(pos, 5) do
                C.hurt(c.p, id, 9, "holy_hit")
            end
            local e = game.entity(c.p)
            if e and kit.dist(e.pos, pos) < 5.5 then
                health.heal(c.p, 4)
            end
        end })
    end,
    function(c)
        play("sk_paladin_4", c.pos, 0.29)
        for _, q in C.friends(c.p, 10) do
            C.heal(q, 45, "holy_aura")
        end
    end,
    function(c)
        play("sk_paladin_5", c.pos, 0.23)
        flair.effect("holy_aura", c.pos)
        C.buff(c.p, "dawn", 5, { label = "Dawnward", immune = true })
    end,
}

---------------------------------------------------------------- hunter

S.hunter = {
    function(c)
        play("sk_hunter_1", c.pos, 0.32)
        bolt(c, { speed = 60, model = "p_arrow", trail = "steel_hit", fx = "steel_burst", gravity = 2 }, function(id)
            if id then
                C.hurt(c.p, id, 55, "blood_hit")
            end
        end)
    end,
    function(c)
        play("sk_hunter_2", c.pos, 0.32)
        local _, e = C.target(c.p, c.aim, c.eye, 30)
        local dir = if e then C.unit(e.pos.x - c.eye.x, e.pos.y + 0.8 - c.eye.y, e.pos.z - c.eye.z) else c.aim
        for k = -2, 2 do
            local a = k * 0.09
            local d = { x = dir.x * math.cos(a) - dir.z * math.sin(a), y = dir.y + 0.01, z = dir.x * math.sin(a) + dir.z * math.cos(a) }
            C.shoot(c.p, { from = hand(c), dir = d, speed = 44, gravity = 4, model = "p_arrow" }, function(id)
                if id then
                    C.hurt(c.p, id, 19, "steel_hit")
                end
            end)
        end
    end,
    function(c)
        local pos = C.spot(c.p, c.aim, c.eye, 7)
        play("sk_hunter_3", pos, 0.23)
        local trap = C.zone({ pos = pos, radius = 1.1, seconds = 30, every = 0.2, fx = "frost_hit", tick = function(z)
            if #C.around(pos, 1.9) > 0 then
                z.over = true
                play("snare_snap", pos, 0.26)
                ring("frost_burst", pos, 2.5, 8)
                for _, id in C.around(pos, 4) do
                    C.stun(id, 4, "frost_hit")
                    C.hurt(c.p, id, 12)
                end
            end
        end })
        if c.me.trap then
            c.me.trap.over = true
        end
        c.me.trap = trap
    end,
    function(c)
        for _, id in C.around(c.pos, 5) do
            C.slow(id, 4, 0.4)
            game.effect("frost_hit", at(game.entity(id)))
        end
        play("sk_hunter_4", c.pos, 0.32)
        local f = C.flat(c.aim)
        C.soften(c.p, 3)
        game.launch(c.p, { x = -f.x * 15, y = 8.5, z = -f.z * 15 })
    end,
    function(c)
        play("wolf_howl", c.pos, 0.2)
        pet(c, { damage = 12, every = 0.8 }, "wolf", "Great wolf", 25)
    end,
}

---------------------------------------------------------------- rogue

S.rogue = {
    function(c)
        local id, _, no = aimed(c, 3.8)
        if not id then
            return no
        end
        C.channel(c.p, 2, 0.16, function(e)
            play("sk_rogue_1", e.pos, 0.25)
            game.swing(c.p)
            if game.entity(id) then
                C.dot(c.p, id, "poison", 18, 6, "nature_hit")
                C.hurt(c.p, id, 15, "blood_hit")
            end
        end)
    end,
    function(c)
        local id, e, no = aimed(c, 18)
        if not id then
            return no
        end
        local away = { x = e.pos.x - c.pos.x, y = 0, z = e.pos.z - c.pos.z }
        local spot = C.beyond(e.pos, away, 1.6) or C.beyond(e.pos, { x = -away.x, y = 0, z = -away.z }, 1.6)
        if not spot then
            return "There is no room behind it"
        end
        flair.effect("shadow_burst", at(c.e))
        play("sk_rogue_2", c.pos, 0.29)
        C.soften(c.p, 1)
        game.move(c.p, spot)
        flair.effect("shadow_burst", { x = spot.x, y = spot.y + 1, z = spot.z })
        C.stun(id, 1)
        C.buff(c.p, "step", 3, { label = "From behind", dmg = 1.3 })
    end,
    function(c)
        game.effect("smoke", at(c.e, 0.5))
        flair.effect("shadow_burst", at(c.e))
        play("sk_rogue_3", c.pos, 0.23)
        C.buff(c.p, "vanish", 6, { label = "Unseen", hidden = true, dmg = 2.5, speed = 1.25 })
    end,
    function(c)
        local pos = c.pos
        play("sk_rogue_4", pos, 0.29)
        C.zone({ pos = pos, radius = 4.5, seconds = 4, every = 0.5, fx = "smoke", tick = function()
            for _, id in C.around(pos, 4.5) do
                C.stun(id, 0.8, "stars")
            end
        end })
    end,
    function(c)
        play("sk_rogue_5", c.pos, 0.32)
        ring("steel_hit", { x = c.pos.x, y = c.pos.y + 1, z = c.pos.z }, 1, 8)
        local any = false
        for _, id in C.around(c.pos, 7) do
            any = true
            beam("steel_trail", at(c.e, 1.2), at(game.entity(id)))
            C.hurt(c.p, id, 26, "blood_hit")
        end
        if not any then
            ring("steel_trail", { x = c.pos.x, y = c.pos.y + 1, z = c.pos.z }, 5, 16)
        end
    end,
}

---------------------------------------------------------------- priest

S.priest = {
    function(c)
        local id, e, no = aimed(c, 25)
        if not id then
            return no
        end
        play("sk_priest_1", c.pos, 0.20)
        beam("shadow_trail", hand(c), at(e))
        flair.effect("shadow_burst", at(e))
        C.dot(c.p, id, "pain", 40, 8, "shadow_hit", { leech = 0.5 })
    end,
    function(c)
        play("sk_priest_2", c.pos, 0.25)
        for _, q in C.friends(c.p, 10) do
            C.heal(q, 20, "holy_aura")
            C.buff(q, "renewal", 8, { label = "Renewal", regen = 5 })
        end
    end,
    function(c)
        play("sk_priest_3", c.pos, 0.20)
        ring("holy_hit", { x = c.pos.x, y = c.pos.y + 0.9, z = c.pos.z }, 0.9, 8)
        C.buff(c.p, "ward", 20, { label = "Ward", shield = 50 * C.power(c.p), fx = "holy_hit" })
    end,
    function(c)
        play("sk_priest_4", c.pos, 0.23)
        ring("shadow_burst", c.pos, 3, 10)
        ring("shadow_hit", c.pos, 7, 18)
        for _, id in C.around(c.pos, 9) do
            C.fear(id, c.pos, 4)
            C.hurt(c.p, id, 6, "shadow_burst")
        end
    end,
    function(c)
        play("sk_priest_5", c.pos, 0.23)
        local from = hand(c)
        local hit = game.hit_scan(c.eye, c.aim, 24, game.entities())
        local far = if hit then hit.distance else 24
        local to = { x = c.eye.x + c.aim.x * far, y = c.eye.y + c.aim.y * far, z = c.eye.z + c.aim.z * far }
        local first = C.target(c.p, c.aim, c.eye, 24)
        if first then
            local e = game.entity(first)
            local d = C.unit(e.pos.x - from.x, e.pos.y + 0.9 - from.y, e.pos.z - from.z)
            to = { x = from.x + d.x * 24, y = from.y + d.y * 24, z = from.z + d.z * 24 }
        end
        beam("holy_trail", from, to, 0.9)
        local line = C.unit(to.x - from.x, to.y - from.y, to.z - from.z)
        for id, e in C.foes_near(c.pos, 25) do
            local v = { x = e.pos.x - from.x, y = e.pos.y + 0.8 - from.y, z = e.pos.z - from.z }
            local along = v.x * line.x + v.y * line.y + v.z * line.z
            local off = kit.dist(v, { x = line.x * along, y = line.y * along, z = line.z * along })
            if along > 0 and off < 1.4 and (id == first or game.can_see(c.p, id)) then
                C.hurt(c.p, id, 50, "holy_burst")
            end
        end
    end,
}

---------------------------------------------------------------- shaman

S.shaman = {
    function(c)
        local id, e, no = aimed(c, 22)
        if not id then
            return no
        end
        play("sk_shaman_1", c.pos, 0.25)
        local from, done = hand(c), {}
        local amount = 30
        for _ = 1, 4 do
            done[id] = true
            local pos = at(e)
            beam("storm_trail", from, pos, 0.6)
            C.hurt(c.p, id, amount, "storm_burst")
            from, amount = pos, amount * 0.8
            id = nil
            for _, other in C.around(e.pos, 8) do
                if not done[other] then
                    id, e = other, game.entity(other)
                    break
                end
            end
            if not id then
                break
            end
        end
    end,
    function(c)
        play("sk_shaman_2", c.pos, 0.23)
        bolt(c, { speed = 24, gravity = 4, model = "p_fire", trail = "fire_trail", fx = "fire_burst" }, function(id, pos)
            play("fire_hit", pos, 0.22)
            if id then
                C.dot(c.p, id, "molten", 20, 5, "fire_hit")
                C.hurt(c.p, id, 34)
            end
        end)
    end,
    function(c)
        local spot = C.beyond(c.pos, c.aim, 2) or c.pos
        local y = game.ground(spot.x, spot.z)
        local pos = { x = spot.x, y = if y and math.abs(y - spot.y) < 2 then y else spot.y, z = spot.z }
        local totem = game.spawn({ kind = "totem", pos = pos, model = "totem" })
        play("sk_shaman_3", pos, 0.25)
        C.zone({ pos = pos, radius = 6, seconds = 12, every = 1, fx = "jade_hit", tick = function()
            for _, q in kit.players() do
                if kit.dist(q.pos, pos) < 6.5 then
                    health.heal(q.id, 5 * C.power(c.p))
                end
            end
            flair.effect("jade_burst", { x = pos.x, y = pos.y + 1.3, z = pos.z })
        end, on_end = function()
            if game.entity(totem) then
                game.effect("poof", pos)
                game.remove(totem)
            end
        end })
    end,
    function(c)
        play("sk_shaman_4", c.pos, 0.32)
        ring("dust", c.pos, 2, 10)
        ring("earth_burst", c.pos, 4.5, 16)
        for _, id in C.around(c.pos, 6.5) do
            C.throw(id, c.pos, 4, 7)
            C.stun(id, 2)
            C.hurt(c.p, id, 24, "earth_burst")
        end
    end,
    function(c)
        play("wolf_howl", c.pos, 0.12)
        flair.effect("storm_burst", at(c.e))
        C.buff(c.p, "wolf", 8, { label = "Spirit Wolf", speed = 1.6, jump = 1.8, rig = "wolf" })
    end,
}

---------------------------------------------------------------- mage

S.mage = {
    function(c)
        play("fire_cast", c.pos, 0.22)
        bolt(c, { speed = 30, model = "p_fire", trail = "fire_trail", fx = "fire_burst" }, function(id, pos)
            play("fire_hit", pos, 0.28)
            flair.effect("explosion", pos)
            for _, other in C.around({ x = pos.x, y = pos.y - 0.8, z = pos.z }, 3) do
                if other ~= id then
                    C.hurt(c.p, other, 20, "fire_hit")
                end
            end
            if id then
                C.hurt(c.p, id, 40, "fire_hit")
            end
        end)
    end,
    function(c)
        play("sk_mage_2", c.pos, 0.32)
        ring("frost_burst", c.pos, 2.5, 10)
        ring("frost_hit", c.pos, 6, 20)
        for _, id in C.around(c.pos, 7) do
            C.root(id, 4)
            C.hurt(c.p, id, 12, "frost_burst")
        end
    end,
    function(c)
        local spot = C.beyond(c.pos, c.aim, 9)
        if not spot then
            return "There is no room to blink to"
        end
        flair.effect("arcane_burst", at(c.e))
        play("sk_mage_3", c.pos, 0.21)
        C.soften(c.p, 2)
        game.move(c.p, spot)
        flair.effect("arcane_burst", { x = spot.x, y = spot.y + 1, z = spot.z })
    end,
    function(c)
        play("sk_mage_4", c.pos, 0.23)
        ring("frost_hit", { x = c.pos.x, y = c.pos.y + 0.9, z = c.pos.z }, 0.9, 10)
        C.buff(c.p, "barrier", 20, { label = "Frost Barrier", shield = 40 * C.power(c.p), thorns = true, fx = "frost_hit" })
    end,
    function(c)
        local pos = C.spot(c.p, c.aim, c.eye, 30)
        ring("fire_hit", pos, 3.5, 14)
        play("sk_mage_5", c.pos, 0.23)
        local from = { x = pos.x - 5, y = pos.y + 20, z = pos.z - 3 }
        C.shoot(c.p, { from = from, dir = { x = 5, y = -20, z = 3 }, speed = 24, model = "p_meteor", trail = "fire_burst", fx = "fire_burst", radius = 0.1 }, function() end)
        game.after(0.88, function()
            flair.effect("explosion", pos)
            ring("fire_burst", pos, 2.5, 10)
            play("boom", pos, 0.3)
            for _, id in C.around(pos, 4.5) do
                C.throw(id, pos, 3, 6)
                C.hurt(c.p, id, 80, "fire_burst")
            end
        end)
    end,
}

---------------------------------------------------------------- warlock

local function blight(p, id)
    C.dot(p, id, "blight", 48, 8, "fel_hit", { on_death = function(e)
        for _, other in C.around(e.pos, 7) do
            flair.effect("fel_burst", at(game.entity(other)))
            blight(p, other)
        end
    end })
end

S.warlock = {
    function(c)
        local id, e, no = aimed(c, 25)
        if not id then
            return no
        end
        play("sk_warlock_1", c.pos, 0.20)
        beam("fel_trail", hand(c), at(e))
        blight(c.p, id)
    end,
    function(c)
        play("sk_warlock_2", c.pos, 0.28)
        bolt(c, { speed = 20, model = "p_ruin", trail = "fel_trail", fx = "fel_burst", radius = 0.45, life = 3 }, function(id, pos)
            play("boom", pos, 0.18)
            ring("fel_hit", pos, 1, 8)
            if id then
                C.hurt(c.p, id, 60)
            end
        end)
    end,
    function(c)
        local id, _, no = aimed(c, 16)
        if not id then
            return no
        end
        play("sk_warlock_3", c.pos, 0.20)
        C.channel(c.p, 10, 0.3, function(me)
            local e = game.entity(id)
            if not e or kit.dist(e.pos, me.pos) > 18 then
                return false
            end
            beam("fel_trail", at(e), at(me, 1.1), 1.1)
            C.hurt(c.p, id, 5, "fel_hit")
            health.heal(c.p, 5 * C.power(c.p))
            return true
        end)
    end,
    function(c)
        play("sk_warlock_4", c.pos, 0.23)
        flair.effect("fel_burst", c.pos)
        pet(c, { damage = 11, every = 1.1, range = 14, shot = "p_fire", fx = "fire_hit" }, "imp", "Imp", 25)
    end,
    function(c)
        local g = c.me.gate
        if g and not g.over then
            if kit.dist(g.pos, c.pos) > 120 then
                return "The gate is too far away"
            end
            flair.effect("shadow_burst", at(c.e))
            play("sk_warlock_5", c.pos, 0.29)
            C.soften(c.p, 2)
            game.move(c.p, { x = g.pos.x, y = g.pos.y + 0.1, z = g.pos.z })
            flair.effect("shadow_burst", g.pos)
            g.over = true
            c.me.gate = nil
            return
        end
        play("sk_warlock_5", c.pos, 0.24)
        c.me.gate = C.zone({ pos = c.pos, radius = 0.8, seconds = 60, every = 5, fx = "fel_hit", tick = function() end, on_end = function()
            c.me.gate = nil
        end })
        return nil, 1.5 -- ready again at once, to go back
    end,
}

---------------------------------------------------------------- monk

S.monk = {
    function(c)
        C.channel(c.p, 5, 0.14, function(e)
            local aim = aiming.of(c.p)
            game.swing(c.p)
            play("sk_monk_1", e.pos, 0.20)
            for _, id in C.cone(e.pos, aim or c.aim, 4, 0.4) do
                C.hurt(c.p, id, 9, "jade_hit")
            end
        end)
    end,
    function(c)
        local dir = c.aim
        local l = c.me.last
        if l and (math.abs(l.x) + math.abs(l.z)) > 0.5 then
            dir = { x = l.x, y = 0, z = l.z }
        end
        play("sk_monk_2", c.pos, 0.25)
        C.buff(c.p, "tumble", 0.5, { label = "Tumble", immune = true })
        C.dash(c.p, { x = dir.x, y = 0, z = dir.z }, 17, 0.45, function(pos)
            game.effect("jade_trail", pos)
        end)
    end,
    function(c)
        play("sk_monk_3", c.pos, 0.29)
        ring("jade_hit", c.pos, 2.8, 14)
        for _, id in C.around(c.pos, 4.5) do
            C.stun(id, 3)
            C.hurt(c.p, id, 14, "jade_hit")
        end
    end,
    function(c)
        play("sk_monk_4", c.pos, 0.23)
        C.heal(c.p, 5, "jade_aura")
        C.buff(c.p, "tea", 6, { label = "Mountain Tea", regen = 7, cut = 0.3 })
    end,
    function(c)
        local id, e, no = aimed(c, 4.5)
        if not id then
            return no
        end
        play("sk_monk_5", c.pos, 0.32)
        C.stun(id, 1.5)
        C.throw(id, c.pos, 3, 13)
        game.after(1.2, function()
            if game.entity(id) then
                flair.effect("earth_burst", game.entity(id).pos)
                C.hurt(c.p, id, 14)
            end
        end)
        flair.effect("jade_burst", at(e))
        C.hurt(c.p, id, 42)
    end,
}

---------------------------------------------------------------- druid

S.druid = {
    function(c)
        local id, e, no = aimed(c, 28)
        if not id then
            return no
        end
        play("sk_druid_1", c.pos, 0.20)
        beam("arcane_trail", { x = e.pos.x, y = e.pos.y + 9, z = e.pos.z }, at(e), 0.5)
        C.dot(c.p, id, "moon", 24, 6, "arcane_hit")
        C.hurt(c.p, id, 20, "arcane_burst")
    end,
    function(c)
        local pos = C.spot(c.p, c.aim, c.eye, 22)
        play("sk_druid_2", pos, 0.32)
        ring("nature_burst", pos, 2.5, 10)
        C.zone({ pos = pos, radius = 4, seconds = 5, every = 1, fx = "nature_hit", tick = function(z)
            for _, id in C.around(pos, 4.2) do
                C.root(id, math.max(0.5, z.ends - game.time()))
                C.hurt(c.p, id, 5, "nature_hit")
            end
        end })
    end,
    function(c)
        play("sk_druid_3", c.pos, 0.25)
        C.heal(c.p, 25)
        C.buff(c.p, "regrowth", 6, { label = "Regrowth", regen = 5 })
    end,
    function(c)
        if c.me.buffs.bear then
            C.unbuff(c.p, "bear")
            return
        end
        C.unbuff(c.p, "cat")
        play("bear_roar", c.pos, 0.20)
        flair.effect("earth_burst", at(c.e))
        C.heal(c.p, 15, "nature_burst")
        C.buff(c.p, "bear", 15, { label = "Bear Shape", cut = 0.5, arm = "arm_bear", rig = "bear",
            claws = { damage = 24, every = 0.65, reach = 3.6, fx = "blood" } })
    end,
    function(c)
        if c.me.buffs.cat then
            C.unbuff(c.p, "cat")
            return
        end
        C.unbuff(c.p, "bear")
        play("sk_druid_5", c.pos, 0.29)
        flair.effect("nature_burst", at(c.e))
        local f = C.flat(c.aim)
        C.soften(c.p, 3)
        game.launch(c.p, { x = f.x * 15, y = 7, z = f.z * 15 })
        C.buff(c.p, "cat", 12, { label = "Cat Shape", speed = 1.45, jump = 2.1, arm = "arm_cat", rig = "cat",
            claws = { damage = 13, every = 0.32, reach = 3.5, fx = "blood", bleed = 9 } })
    end,
}

---------------------------------------------------------------- demon hunter

S.demonhunter = {
    function(c)
        local id, e, no = aimed(c, 20)
        if not id then
            return no
        end
        local done = {}
        local function throw_at(from, target, left)
            local te = game.entity(target)
            if not te then
                return
            end
            done[target] = true
            play("sk_demonhunter_1", from, 0.23)
            C.shoot(c.p, { from = from, dir = { x = te.pos.x - from.x, y = te.pos.y + 0.9 - from.y, z = te.pos.z - from.z }, speed = 30, model = "p_glaive", trail = "fel_trail" }, function(hit, pos)
                if hit then
                    local there = game.entity(hit).pos
                    C.hurt(c.p, hit, 22, "fel_hit")
                    if left > 1 then
                        for _, other in C.around(there, 10) do
                            if not done[other] then
                                throw_at({ x = pos.x, y = pos.y + 1.4, z = pos.z }, other, left - 1)
                                break
                            end
                        end
                    end
                end
            end)
        end
        throw_at(hand(c), id, 3)
    end,
    function(c)
        play("sk_demonhunter_2", c.pos, 0.32)
        local done = {}
        M.gain(c.p, 20)
        C.buff(c.p, "rush", 0.5, { label = "Ember Rush", cut = 0.8 })
        C.dash(c.p, c.aim, 26, 0.42, function(pos)
            flair.effect("fel_burst", { x = pos.x, y = pos.y + 0.4, z = pos.z })
            for _, id in C.around(pos, 2.4) do
                if not done[id] then
                    done[id] = true
                    C.hurt(c.p, id, 22, "fel_hit")
                end
            end
        end)
    end,
    function(c)
        play("sk_demonhunter_3", c.pos, 0.29)
        C.channel(c.p, 8, 0.25, function(e)
            local aim, eye = aiming.of(c.p)
            if not aim then
                return false
            end
            local hit = game.raycast(eye, aim, 14)
            local far = if hit then hit.distance else 14
            for _, side in { -0.12, 0.12 } do
                local from = { x = eye.x - aim.z * side + aim.x * 2, y = eye.y - 0.12 + aim.y * 2, z = eye.z + aim.x * side + aim.z * 2 }
                beam("fel_trail", from, { x = eye.x + aim.x * far, y = eye.y + aim.y * far, z = eye.z + aim.z * far }, 1)
            end
            for _, id in C.cone(e.pos, aim, 14, 0.9) do
                C.hurt(c.p, id, 11, "fel_hit")
            end
            return true
        end)
    end,
    function(c)
        play("sk_demonhunter_4", c.pos, 0.32)
        flair.effect("shadow_burst", at(c.e))
        local f = C.flat(c.aim)
        C.soften(c.p, 7)
        C.buff(c.p, "wings", 5, { label = "Torn Wings", gravity = 7, speed = 1.5 })
        game.launch(c.p, { x = f.x * 8, y = 11, z = f.z * 8 })
    end,
    function(c)
        play("sk_demonhunter_5", c.pos, 0.32)
        ring("fel_burst", c.pos, 1.5, 10)
        for _, id in C.around(c.pos, 4) do
            C.throw(id, c.pos, 8, 5)
            C.hurt(c.p, id, 15, "fel_burst")
        end
        C.buff(c.p, "demon", 12, { label = "Inner Demon", dmg = 1.4, leech = 0.25, speed = 1.25, rig = "person_dark" })
    end,
}

---------------------------------------------------------------- death knight

S.deathknight = {
    function(c)
        local id, _, no = aimed(c, 4.2)
        if not id then
            return no
        end
        local missing = 1 - health.get(c.p) / health.max(c.p)
        play("sk_deathknight_1", c.pos, 0.23)
        C.hurt(c.p, id, 30, "frost_burst")
        C.heal(c.p, 10 + 30 * missing, "blood_aura")
    end,
    function(c)
        local id, e, no = aimed(c, 20)
        if not id then
            return no
        end
        play("sk_deathknight_2", c.pos, 0.20)
        beam("frost_trail", hand(c), at(e))
        local f = C.flat(c.aim)
        C.pull(id, { x = c.pos.x + f.x * 1.9, y = c.pos.y + 0.2, z = c.pos.z + f.z * 1.9 })
        C.hurt(c.p, id, 8, "frost_hit")
        M.gain(c.p, 15)
    end,
    function(c)
        local pos = C.spot(c.p, c.aim, c.eye, 12)
        play("sk_deathknight_3", pos, 0.29)
        C.zone({ pos = pos, radius = 4.5, seconds = 8, every = 1, fx = "blood_hit", tick = function()
            for _, id in C.around(pos, 4.7) do
                C.slow(id, 1.5, 0.45)
                C.hurt(c.p, id, 10, "shadow_hit")
            end
        end })
    end,
    function(c)
        play("sk_deathknight_4", c.pos, 0.21)
        flair.effect("frost_burst", c.pos)
        pet(c, { damage = 14, every = 0.9 }, "skeleton", "Raised bones", 25)
    end,
    function(c)
        play("sk_deathknight_5", c.pos, 0.29)
        ring("bone_hit", { x = c.pos.x, y = c.pos.y + 0.9, z = c.pos.z }, 1, 8)
        C.buff(c.p, "bones", 30, { label = "Bone Ward", charges = 4 })
    end,
}

---------------------------------------------------------------- evoker

S.evoker = {
    function(c)
        local id, e = C.target(c.p, c.aim, c.eye, 26)
        play("sk_evoker_1", c.pos, 0.21)
        if id and e then
            bolt(c, { speed = 32, model = "p_fire", trail = "fire_trail", fx = "fire_burst" }, function(hit)
                if hit then
                    C.hurt(c.p, hit, 34, "fire_hit")
                end
            end)
        else
            C.heal(c.p, 20, "fire_aura")
        end
    end,
    function(c)
        play("sk_evoker_2", c.pos, 0.32)
        C.channel(c.p, 4, 0.2, function(e)
            local aim, eye = aiming.of(c.p)
            if not aim then
                return false
            end
            for _, side in { -0.35, 0, 0.35 } do
                local d = { x = aim.x - aim.z * side, y = aim.y, z = aim.z + aim.x * side }
                game.effect("fire_breath", { x = eye.x + d.x, y = eye.y - 0.3 + d.y, z = eye.z + d.z }, d)
            end
            for _, id in C.cone(e.pos, aim, 8.5, 0.72) do
                C.dot(c.p, id, "breath", 18, 6, "fire_hit")
                C.hurt(c.p, id, 10, "fire_hit")
            end
            return true
        end)
    end,
    function(c)
        play("sk_evoker_3", c.pos, 0.32)
        C.buff(c.p, "flight", 2.4, { label = "Deep Flight", gravity = 4, cut = 0.5 })
        C.soften(c.p, 5)
        game.launch(c.p, { x = 0, y = 9, z = 0 })
        local burnt, beat = {}, 0
        game.after(0.35, function()
            if not game.entity(c.p) or health.is_dead(c.p) then
                return
            end
            C.dash(c.p, c.aim, 15, 1.5, function(pos)
                beat += 1
                if beat % 4 == 0 then
                    local down = game.raycast({ x = pos.x, y = pos.y + 0.5, z = pos.z }, { x = 0, y = -1, z = 0 }, 14)
                    if down then
                        flair.effect("fire_burst", down.point)
                        for _, id in C.around(down.point, 4) do
                            if not burnt[id] then
                                burnt[id] = true
                                C.dot(c.p, id, "breath", 18, 6, "fire_hit")
                                C.hurt(c.p, id, 36, "fire_burst")
                            end
                        end
                    end
                end
            end)
            C.soften(c.p, 5)
        end)
    end,
    function(c)
        local pos = c.pos
        ring("nature_hit", pos, 1, 8)
        play("sk_evoker_4", pos, 0.20)
        game.after(1, function()
            play("bloom_heal", pos, 0.26)
            ring("nature_burst", pos, 3, 14)
            for _, q in kit.players() do
                if kit.dist(q.pos, pos) < 8 then
                    C.heal(q.id, 45)
                end
            end
        end)
    end,
    function(c)
        play("sk_evoker_5", c.pos, 0.32)
        for _, r in { 2, 4 } do
            for k = -2, 2 do
                local a = math.atan2(c.aim.z, c.aim.x) + k * 0.3
                game.effect("dust", { x = c.pos.x + math.cos(a) * r, y = c.pos.y + 0.6, z = c.pos.z + math.sin(a) * r })
            end
        end
        for _, id in C.cone(c.pos, c.aim, 7, 0.4) do
            C.stun(id, 1.4)
            C.throw(id, c.pos, 14, 7)
            C.hurt(c.p, id, 12, "steel_hit")
        end
    end,
}

---------------------------------------------------------------- power, cooldowns and the skill bar

local books = {} -- player -> { class, pools = { class -> amount }, ready = { class..k -> time }, full = {...} }

local function book(p)
    local b = books[p]
    if not b then
        b = { pools = {}, ready = {}, full = {}, gcd = 0, fought = 0 }
        books[p] = b
    end
    return b
end

M.book = book -- for the developer menu: no cooldowns

function M.class_of(p)
    return books[p] and books[p].class
end

function M.gain(p, n)
    local b = book(p)
    local c = b.class
    if c and c.power.kind == "rage" then
        b.pools[c.id] = math.min(100, (b.pools[c.id] or 0) + n)
        b.fought = game.time()
    end
end

local function text_of(p)
    local out, now = {}, game.time()
    for _, b in C.of(p).buffs do
        if not b.label then
            continue
        end
        local s = b.label
        if b.shield then
            s ..= " " .. math.ceil(b.shield)
        elseif b.charges then
            s ..= " x" .. b.charges
        else
            s ..= " " .. math.ceil(b.ends - now) .. "s"
        end
        table.insert(out, s)
    end
    table.sort(out)
    return if #out > 0 then table.concat(out, "    ") else nil
end

local NAMES = { gloomling = "Gloomling", rattler = "Rattler", puffcap = "Puffcap", warden = "The Warden", dummy = "Practice dummy", zombie = "Zombie", nest = "Nest", animal = "Animal" }

local function show_target(p)
    local m = C.of(p)
    local id = m.target
    local e = id and game.entity(id)
    if not e or game.time() - m.seen > 6 then
        local aim, eye = aiming.of(p)
        id = aim and C.target(p, aim, eye, 24)
        e = id and game.entity(id)
        m.target = id
        if id then
            m.seen = game.time()
        end
    end
    if e then
        local ail = C.ailing(id)
        local name = if e.name ~= "" then e.name else NAMES[e.kind] or e.kind
        game.ui_set(p, "foe", name .. (if ail then "  (" .. ail .. ")" else ""))
        game.ui_set(p, "foe_hp", math.max(1, math.ceil(100 * health.get(id) / health.max(id))))
    else
        game.ui_set(p, "foe", nil)
        game.ui_set(p, "foe_hp", nil)
    end
end

function M.show(p)
    local b = book(p)
    local c = b.class
    if not c then
        for _, key in { "k1", "k2", "k3", "k4", "k5", "cls", "pow", "pow_c", "pow_t", "foe", "foe_hp" } do
            game.ui_set(p, key, nil)
        end
        game.ui_set(p, "buffs", text_of(p))
        return
    end
    local now, pool = game.time(), b.pools[c.id] or 0
    for k, s in c.skills do
        local key = c.id .. k
        local left = math.max(0, (b.ready[key] or 0) - now)
        game.ui_set(p, "k" .. k, {
            icon = s.icon, count = if left > 0.2 then math.ceil(left) else nil,
            left = if left > 0.2 then 1 - left / (b.full[key] or s.cd) else nil,
            dim = left > 0.2 or pool < s.cost, tip = s.name .. "\n" .. s.tip,
        })
    end
    game.ui_set(p, "cls", c.name)
    game.ui_set(p, "pow", math.floor(pool))
    game.ui_set(p, "pow_c", c.power.colour)
    game.ui_set(p, "pow_t", c.power.name .. " " .. math.floor(pool))
    game.ui_set(p, "buffs", text_of(p))
    show_target(p)
end

-- Called whenever what is in the hand may have changed.
function M.wield(p, item)
    local b = book(p)
    local c = item and classes.BY_WEAPON[item] or nil
    if b.class == c then
        return
    end
    local m = C.of(p)
    b.class = c
    m.channel = nil
    m.gain = if c and c.power.kind == "rage" then function(n)
        M.gain(p, n)
    end else nil
    if C.shape(p) then
        for _, key in { "bear", "cat" } do
            C.unbuff(p, key)
        end
    end
    if c and not b.pools[c.id] then
        b.pools[c.id] = if c.power.kind == "rage" then 30 else 100
    end
    if c then
        b.gcd = math.max(b.gcd, game.time() + 0.15)
    end
    M.show(p)
end

-- How the body moves: the weapon's own strike, then skills 1 to 5 (false:
-- the skill itself moves the body, or changes its shape).
local ACTS = {
    warrior = { "slash", "smash", "thrust", "spin", "call", "smash" },
    paladin = { "smash", "smash", "cast", "slam", "call", "call" },
    hunter = { "shoot", "shoot", "shoot", "use", false, "call" },
    rogue = { "twin", "twin", false, "use", "use", "spin" },
    priest = { "cast", "cast", "call", "call", "call", "cast" },
    shaman = { "slash", "cast", "cast", "slam", "slam", false },
    mage = { "cast", "cast", "slam", false, "call", "call" },
    warlock = { "cast", "cast", "cast", "cast", "call", "call" },
    monk = { "staff", "palms", false, "spin", "eat", "thrust" },
    druid = { "cast", "call", "cast", "call", false, false },
    demonhunter = { "twin", "cast", false, "call", false, "call" },
    deathknight = { "slash", "slash", "cast", "slam", "call", "call" },
    evoker = { "cast", "cast", "cast", "call", "call", "slam" },
}

-- What skills do to the walls of the dead cities: { radius, power, seconds
-- until it lands, "self" where the caster stands or "aim" where they look }.
-- Bolts that meet a wall hit it by themselves (combat.luau, C.on_wall).
local WRECK = {
    warrior = { { 1.4, 70, 0.2, "aim" }, false, { 3, 60, 0.4, "self" }, false, { 2.2, 160, 0.3, "aim" } },
    paladin = { { 1.4, 80, 0.25, "aim" }, { 1.8, 90, 0.4, "aim" }, { 4, 45, 0.5, "self" }, false, false },
    hunter = { { 1.2, 90, 0.2, "aim" }, false, false, false, false },
    rogue = { { 1.2, 60, 0.2, "aim" }, false, false, false, { 2.4, 45, 0.3, "self" } },
    priest = { false, false, false, false, { 2.2, 130, 0.3, "aim" } },
    shaman = { { 1.8, 90, 0.1, "aim" }, { 2.4, 120, 0.3, "aim" }, false, { 5, 110, 0.5, "self" }, false },
    mage = { { 2.4, 120, 0, "bolt" }, false, false, false, { 4.6, 320, 1.1, "aim" } },
    warlock = { false, { 2.6, 150, 0, "bolt" }, false, false, false },
    monk = { { 1.6, 90, 0.3, "aim" }, false, { 2, 40, 0.2, "self" }, false, { 1.8, 110, 0.3, "aim" } },
    druid = { { 2.4, 120, 0.4, "aim" }, false, false, false, false },
    demonhunter = { { 1.4, 70, 0, "bolt" }, { 1.8, 70, 0.3, "self" }, { 1.4, 120, 0.3, "aim" }, false, false },
    deathknight = { { 1.4, 80, 0.2, "aim" }, false, { 4, 45, 0.5, "self" }, false, false },
    evoker = { { 2, 90, 0, "bolt" }, { 3, 110, 0.3, "aim" }, false, false, { 4, 90, 0.3, "self" } },
}

-- Where the player looks, on whatever wall is there.
local function wall_at(p, aim, eye, range)
    local hit = game.raycast(eye, aim, range)
    return hit and hit.point
end

local loaded = {} -- player -> what the bolt in the air does to a wall
C.on_wall = function(p, pos)
    local w = loaded[p]
    if w and game.time() < w.till then
        loaded[p] = nil
        city.hit(pos, w.radius, w.power * C.power(p), p)
    else
        city.hit(pos, 0.9, 24, p)
    end
end

local function wreck(p, class, k, aim, eye, pos)
    local w = WRECK[class][k]
    if not w or not city.at(pos.x, pos.z, 40) then
        return false
    end
    if w[4] == "bolt" then
        loaded[p] = { radius = w[1], power = w[2], till = game.time() + 2.5 }
        return true
    end
    local range = if w[1] < 1.7 and w[2] < 85 then 5 else 32
    local at_ = if w[4] == "self" then { x = pos.x, y = pos.y + 1.2, z = pos.z } else wall_at(p, aim, eye, range)
    if at_ then
        game.after(w[3], function()
            city.hit(at_, w[1], w[2] * C.power(p), p)
        end)
    end
    return at_ ~= nil
end

-- A key from 1 to 5. Returns the skill's name, or nil and why not.
function M.cast(p, k, aim, eye)
    local b = book(p)
    local c = b.class
    local s = c and c.skills[k]
    local e = game.entity(p)
    if not s or not e then
        return nil
    end
    local now, key = game.time(), c.id .. k
    if now < b.gcd or C.of(p).dash then
        return nil
    end
    local left = (b.ready[key] or 0) - now
    if left > 0 then
        return nil, s.name .. ": ready in " .. math.ceil(left) .. " s"
    end
    local pool = b.pools[c.id] or 0
    if pool < s.cost then
        return nil, "Not enough " .. string.lower(c.power.name) .. " for " .. s.name
    end
    local me = C.of(p)
    me.channel = nil
    local why, cd = S[c.id][k]({ p = p, e = e, pos = e.pos, aim = aim, eye = eye, me = me })
    local spent = false
    if why then
        -- no foe to use it on: a wall in front will do
        local w = WRECK[c.id][k]
        spent = w and w[4] == "aim" and wreck(p, c.id, k, aim, eye, e.pos)
        if not spent then
            return nil, why
        end
        cd = nil
    end
    b.pools[c.id] = math.max(0, (b.pools[c.id] or 0) - s.cost)
    b.ready[key], b.full[key] = now + (cd or s.cd), cd or s.cd
    b.gcd = now + 0.4
    b.fought = now
    if not spent then
        wreck(p, c.id, k, aim, eye, e.pos)
    end
    game.swing(p)
    moves.act(p, ACTS[c.id][k + 1])
    game.track("cast_" .. key, p)
    M.show(p)
    return s.name
end

-- Left click, and left click held: the weapon's own strike.
function M.strike(p, aim, eye)
    local b = book(p)
    local c, e = b.class, game.entity(p)
    local now = game.time()
    if not c or not e or now < (b.next or 0) or C.of(p).dash then
        return
    end
    local shape = C.shape(p)
    local k = if shape then shape.claws else c.strike
    b.next = now + k.every
    game.swing(p)
    local how = ACTS[c.id][1]
    b.back = not b.back
    moves.act(p, if how == "slash" and b.back then "slash_back" else how)
    if k.model then
        play(if c.id == "hunter" then "bow_shot" else "zap_shot", e.pos, 0.2)
        bolt({ p = p, e = e, pos = e.pos, aim = aim, eye = eye }, { speed = k.speed, gravity = k.gravity, model = k.model, fx = k.fx .. "_hit" }, function(id)
            if id then
                play(if c.id == "hunter" then "arrow_hit" else "magic_hit", game.entity(id).pos, if c.id == "hunter" then 0.5 else 0.25)
                C.hurt(p, id, k.damage)
                M.gain(p, 10)
            end
        end)
        return
    end
    play("sword_swing", e.pos, 0.18)
    local id, te = C.target(p, aim, eye, k.reach)
    if id and te then
        play("sword_hit", te.pos, 0.3)
        if k.bleed then
            C.dot(p, id, "claws", k.bleed, 3, "blood_hit")
        end
        C.hurt(p, id, k.damage, k.fx .. "_hit")
        M.gain(p, 12)
    elseif city.at(e.pos.x, e.pos.z, 4) then
        -- no one there: the wall takes it
        local wall = wall_at(p, aim, eye, k.reach + 0.6)
        if wall then
            city.hit(wall, 0.8, k.damage * 1.5, p)
        end
    end
end

function M.forget(p)
    local m = C.of(p)
    if m.pet and game.entity(m.pet) then
        game.remove(m.pet)
    end
    books[p] = nil
    C.forget(p)
end

function M.reset(p)
    C.unbuff_all(p)
    local m = C.of(p)
    C.stop_dash(p)
    m.channel = nil
end

local REGEN = { mana = 7, energy = 16 }

game.every(0.2, function()
    local now = game.time()
    for p, b in books do
        local e = game.entity(p)
        if e then
            local m = C.of(p)
            if m.was then
                m.last = { x = e.pos.x - m.was.x, y = 0, z = e.pos.z - m.was.z }
            end
            m.was = e.pos
            for _, c in classes.LIST do
                local pool = b.pools[c.id]
                if pool then
                    local n = REGEN[c.power.kind]
                    if n then
                        b.pools[c.id] = math.min(100, pool + n * 0.2)
                    elseif now - b.fought > 8 then
                        b.pools[c.id] = math.max(math.min(pool, 30), pool - 0.8)
                    end
                end
            end
            M.show(p)
        end
    end
end)

return M
